class_name Balance

## ZENTRALE BALANCE-DATEI — hier werden alle Spielwerte gepflegt.
##
## Jede Konstante wird von genau einer Stelle im Code referenziert (die
## Klassen behalten ihre lokalen Konstantennamen und beziehen den Wert von
## hier). Einen Wert ändern = hier ändern; nach der Änderung das Spiel neu
## starten (und bei Balancing-Läufen die Testsuite prüfen — einige Tests
## binden Werte bewusst fest, z. B. die Zauber-Ladungszahlen).
##
## Einheiten-Referenz: 1 Brave-Leben = 60 HP. Zeiten in Sekunden,
## Reichweiten/Radien in Metern (1 Zelle = 1 m), Schaden in HP.

# =============================================================================
# EINHEITEN — Leben, Tempo, Kampfwerte
# =============================================================================

## Mittlere Ruhezeit (s) einer stehenden Einheit, bevor ihre Idle-Animation
## EINMAL durchläuft. Dazwischen zeigt sie einen statischen Standframe — eine
## dauernd wippende Armee machte das Spielbild unruhig. Pro Typ überschreibbar:
## `<TYP>_IDLE_ANIM_INTERVAL` anlegen und in der Unterklasse
## `_idle_anim_interval()` überschreiben (Muster WARRIOR_SHOVE_CHANCE).
## **0.0 stellt die alte Dauerschleife wieder her.**
const UNIT_IDLE_ANIM_INTERVAL: float = 8.0
## Streuung der Ruhezeit als Anteil des Intervalls: bei 0,8 liegt der Abstand
## zweier Wiedergaben zwischen 20 % und 180 % davon (bei 8 s also 1,6 bis
## 14,4 s), im Mittel genau beim Intervall. Ohne Streuung zuckte eine
## angekommene Gruppe im Gleichtakt; 2026-09-05 von 0,4 verdoppelt, weil die
## Abstände im Spiel noch zu gleichmäßig wirkten (Nutzerurteil).
## **Obergrenze:** der Renderer deckelt die Streuung bei
## `1 - Animationsdauer/Intervall` — sie muss kleiner bleiben, sonst könnten
## sich zwei Durchläufe überlappen. Für 8 s und die 1-s-Idle sind das 0,875.
const UNIT_IDLE_ANIM_JITTER: float = 0.8

# --- Brave (Gefolgsmann) ---
const BRAVE_HP: int = 60
const BRAVE_SPEED: float = 4.0
## Aggro-Radius unbeschäftigter Braves (kleine Dorfwache).
const BRAVE_IDLE_AGGRO_RADIUS: float = 3.0
## Tragekapazitaet jedes Arbeiters (Brave, Techniker) je Gang (Nutzervorgabe 2026-12-20: 3 -> 2;
## spaeter ebenso 2 Bretter). Gilt gleich fuer Bauholz, Flaechenauftrag, Einzelbaum, Lager und
## Nachschub: wer Holz sammelt, fuellt die Ladung, solange Quelle und Bedarf reichen (Brave.CARRY_CAPACITY).
const WORKER_CARRY_CAPACITY: int = 2

# --- Krieger ---
const WARRIOR_HP: int = 120
const WARRIOR_SPEED: float = 4.0
## Nahkampf-Multiplikator auf die Basis-Schlagwerte (Punch/Kick/Shove).
## 3,0 -> 2,5 (Nutzervorgabe 2026-09-07): der Krieger schlaegt weniger hart zu,
## tritt dafuer deutlich oefter (s. WARRIOR_KICK_CHANCE).
const WARRIOR_MELEE_STRENGTH: float = 2.5
## Nahkampf-Attackenchancen (Rest = Punch, s. Unit._roll_attack_kind):
## Der Krieger schubst GAR NICHT mehr (2026-09-07, vorher 0,04) und tritt in
## 35 % der Schlaege — 65 % bleiben der Faustschlag.
const WARRIOR_SHOVE_CHANCE: float = 0.0
const WARRIOR_KICK_CHANCE: float = 0.35

# --- Hirschkrieger (Naturhain, Nutzervorgabe 2026-12-29) ---
## Mischwesen aus Hirsch und Affe, aus ZWEI Braves ausgebildet: schneller, zaeher und haerter als
## der Krieger, dafuer ein groesseres Ziel. Reiner Nahkaempfer, nur Schlag und Tritt.
const STAG_WARRIOR_HP: int = 200
const STAG_WARRIOR_SPEED: float = 6.0
const STAG_WARRIOR_MELEE_STRENGTH: float = 4.0
const STAG_WARRIOR_KICK_CHANCE: float = WARRIOR_KICK_CHANCE
## Trefferkreis: Nahkaempfer, Feuerbaelle, Bolzen und Katapultsteine reichen bis an seinen Rand
## (uebrige Fusseinheiten sind ein Punkt). Zauber messen wie bei allen Fusseinheiten zur Mitte.
const STAG_WARRIOR_BODY_RADIUS: float = 0.45
## Gezeichnete Groesse gegenueber den uebrigen Fusseinheiten (mit Geweih rund 2,7 m).
const STAG_WARRIOR_SIZE: float = 1.5

# --- Golem (beschworene Einheit, Zauber 13, 2026-09-06) ---
## Beschworene Riesin, seit 2026-11-15 eine schlanke Figur statt eines 4 x 3 m
## breiten Klotzes: so hoch wie der Wachturm, 2,3 m breit x 1,8 m tief, eigenes
## 3D-Modell, lebt GOLEM_LIFETIME Sekunden (+GOLEM_LIFE_PER_KILL je Kill) und
## zerfaellt dann. 400 -> 800 nach dem ersten Spieltest ("viel zu schwach").
const GOLEM_HP: int = 800
## Statur der Figur: Breite und Tiefe wie bei einer 5,25 m hohen Figur (die
## Zinnen des Wachturms: Schaft 4,2 + Plattform + Zinnen, Nutzervorgabe
## 2026-11-15), die HOEHE aber 10 % weniger — sie wirkte zu schlank
## (Nutzervorgabe, selber Tag). Das Modell ist auf 4 m gebaut; das Spiel skaliert
## Breite/Tiefe mit GOLEM_BUILD_HEIGHT und die Hoehe mit GOLEM_HEIGHT.
## Seit 2026-12-06 (Nutzervorgabe, verfeinertes Modell) gilt das nur noch fuer Daemonen- und
## Genesisgolem: der GOLEM selbst wird gleichmaessig mit GOLEM_HEIGHT skaliert (Golem.model_scale),
## ist also bei gleicher Hoehe 10 % schmaler. Die Groesse seiner Flaechen rechnet weiter mit der
## Breite der gestauchten Statur (Golem.body_width_scale) — an den Werten aendert sich nichts.
const GOLEM_BUILD_HEIGHT: float = 5.25
const GOLEM_HEIGHT: float = 4.725
## Schritte des Golems (Nutzervorgabe 2026-12-05): jeder Aufsetzer eines Fusses im Gang
## (und eines Fusses oder einer Hand im Krebsgang) klingt — erst ab dieser Hoehe, darunter
## stumm. Von dort steigt die Lautstaerke linear bis GOLEM_STEP_FULL_HEIGHT auf 1 (so laut
## wie jeder andere Sound) und bleibt dann dort.
const GOLEM_STEP_SILENT_HEIGHT: float = 30.0
const GOLEM_STEP_FULL_HEIGHT: float = 80.0
const GOLEM_SPEED: float = 3.5
## Nahkampf-Reichweite (Abstand zum Ziel, ab dem angegriffen wird — gross, damit
## die Riesin nicht an ihrem Opfer klebt). Beide Angriffe reichen weiter.
const GOLEM_REACH: float = 3.0
## Koerperbox (Halbmasse im Blickrahmen): 1,55 m breit, 1,22 m tief — erst 75 %,
## dann noch einmal 90 % der frueheren 2,3 x 1,8 m (Nutzer 2026-11-15; die Figur
## selbst misst stehend 2,0 x 1,0 m). Sie bestimmt Auswahl, Schatten und Abstand
## UND, mit der Stufe skaliert, den Trampelradius und die Flaeche, die der Gigant
## einebnet. Die Wirkflaechen der Angriffe stehen unten.
const GOLEM_BODY_HALF_WIDTH: float = 0.77625
const GOLEM_BODY_HALF_DEPTH: float = 0.6075
## =====================================================================================
## ANGRIFFSTABELLE DER GOLEMS (Nutzervorgabe 2026-11-19) — fuer ALLE DREI Golems.
## Jeder Angriff, im Stand wie im Sitzen, hat dieselben Grundwerte. Wie sie mit der Groesse
## wachsen und wie schnell ein Golem ist (der Daemonengolem 15 % schneller), regelt jeder
## Golem selbst (Golem und seine Unterklassen). Die Werte gelten fuer den FRISCH BESCHWORENEN
## Golem (GOLEM_HEIGHT) beim Grundtakt GOLEM_STRIKE_COOLDOWN:
##   damage    Grundschaden des Angriffs auf Stufe 0 — EIGENSTAENDIG (Nutzervorgabe 2026-11-19): kein
##             Angriff haengt am Wert eines anderen, und er waechst nicht mit der Groesse. Jeder Golem
##             gibt seine eigenen Boni je Stufe/Wachstumsstufe dazu, nach der Kategorie `category`
##             (Golem.damage_value; der normale Golem: GOLEM_LEVEL_DAMAGE). Ausnahme Kategorie
##             trample: damage ist ein Vielfaches des Trampelschadens, der aus der Koerperhoehe kommt.
##             Gerundet wird beim Treffer.
##   category  slam (Handschlag), kick (Tritt), drum (Trommeln), swat (Luftschlag), trample (Trampeln):
##             wofuer die Boni der Golems gelten — Kategorien lassen sich gezielt beguenstigen.
##   targets   Anteil der Grundzielzahl (GOLEM_MAX_TARGETS u. a.) in Prozent, abgerundet, mind. 1.
##   cooldown  Abklingzeit in Sekunden, von Angriffsbeginn bis zum naechsten Angriff; waechst mit dem
##             Takt (Golem.strike_cooldown, 3 s bei 80 m). DER EINZIGE ZEITWERT (Nutzervorgabe 2026-11-19):
##             die Animation fuellt immer genau die Abklingzeit (kein Herumstehen im Kampf), und der
##             Aufschlag — und mit ihm der Schaden — faellt beim selben Anteil der Abklingzeit wie im
##             Clip (Laenge und Aufschlag der Clips sind Modelldaten: Golem.ATTACK_CLIP,
##             GolemSitAnim.SIT_CLIP_LENGTH / SIT_CLIP_IMPACT). Kuerzer = schneller UND oefter.
##   area      Groesse der Wirkflaeche in Metern; sie waechst nach `grow`:
##             circle = wie der Kreis des Handschlags (Golem.slam_scale),
##             lane   = wie die Breite der Tritt-Schneise (Golem.reach_factor),
##             limb   = wie die Reichweite (Golem.limb_factor),
##             body   = als Anteil des Koerperradius (Golem.trample_radius),
##             model  = Meter des 4-m-Modells, wachsen wie das Modell.
##             Ab GOLEM_BODY_SCALE_HEIGHT (30 m) wachsen alle Flaechen genau mit dem Koerper.
## Wo eine Flaeche liegt (Abstand vor ihr, Seiten, Laengen am Koerper), steht beim Angriff weiter unten.
##
## STANDANGRIFFE (Nutzervorgaben 2026-11-15/16):
##   slam   Handschlag, gebueckt: Kreis um die Haende GOLEM_SLAM_FORWARD vor ihr.
##   kick   Tritt, stehend: Schneise, area = Breite; Laenge GOLEM_KICK_LENGTH, dahinter GOLEM_KICK_BACK_SHARE.
##   drum   Trommeln, gebueckt: drei Schlaege (Golem.DRUM_HITS), damage = alle drei zusammen; Kreis wie
##          der Handschlag + 10 % (2,6 x 1,1).
##   stomp  Sprung, stehend: Kreis um ihre Mitte, area = Anteil des Koerperradius; endet gebueckt.
##   swat   Luftschlag gegen Luftschiffe: ein Huellentreffer; area = Reichweite (GOLEM_REACH).
const GOLEM_STAND_ATTACKS: Dictionary = {
	&"slam":  {damage = 25.0, category = &"slam",    targets = 100, cooldown = 1.25, area = 2.6,         grow = &"circle"},
	&"kick":  {damage = 45.0, category = &"kick",    targets = 60,  cooldown = 1.8,  area = 1.8,         grow = &"lane"},
	&"drum":  {damage = 42.0, category = &"drum",    targets = 125, cooldown = 1.8,  area = 2.86,        grow = &"circle"},
	&"stomp": {damage = 2.0,  category = &"trample", targets = 200, cooldown = 1.0,  area = 5.0 / 3.0,   grow = &"body"},
	&"swat":  {damage = 25.0, category = &"swat",    targets = 100, cooldown = 1.8,  area = GOLEM_REACH, grow = &"limb"},
}
## SITZANGRIFFE (Nutzervorgaben 2026-11-17/18, scripts/units/golem_sit_combat.gd) — eigene Angriffe mit
## eigenen Grundwerten. Lage und Form der Zonen stehen bei GOLEM_SIT_FOOT_SIDE ff.
## BEZUG 30 m (Nutzervorgabe 2026-11-19): gesessen wird erst ab GOLEM_SIT_MIN_HEIGHT, deshalb gelten die
## Grundwerte der Sitzangriffe (und des Kopfstosses im Krebsstand) fuer einen 30 m grossen Golem — fuer
## ALLE drei Golems gleich, aus den Werten des normalen Golems bei 31,3 m zurueckgerechnet:
##   damage    Schaden bei 30 m. Dazu kommt nur das Wachstum aus Wachstumsstufen, die bei mindestens 30 m
##             beginnen (Golem.sit_damage_growth: der normale Golem keines — nach Stufe 7 waechst sein
##             Schaden nicht mehr —, Daemonen- und Genesisgolem ihres je Kategorie). Stufen davor zaehlen
##             nicht. Kategorie trample: Vielfaches des Trampelschadens (aus der Hoehe), wie im Stand.
##   targets   Anteil der Grundzielzahl des Golems in Prozent — dieselbe wie im Stand.
##   cooldown  Abklingzeit in Sekunden bei 30 m; waechst mit dem Takt des Golems (Golem.strike_cooldown,
##             gemessen am Takt des normalen Golems bei 30 m — der Daemonengolem bleibt 15 % schneller).
##   area      Groesse der Wirkflaeche in Metern bei 30 m (Radius, Reichweite, Breite der Bein-Schneise);
##             waechst genau mit der Koerperbreite (der Daemonengolem ist 25 % breiter).
## Darauf die Sitzfaktoren GOLEM_SIT_MULT_* (alle Sitzangriffe) und die Sitz-Modifikatoren des Golems
## (GOLEM_SIT_MOD, DEMON_GOLEM_SIT_MOD, GENESIS_GOLEM_SIT_MOD; unabhaengig von seiner Stufe).
##   sit_stomp         Fuss-Stampfer (links/rechts, Beine): Kreis um die Landestelle des Schuhs.
##   sit_kick          Bein strecken (links/rechts, Beine): Schneise, area = Beinbreite.
##   sit_wipe          Arm-Wischer (links/rechts, Arme): Kegel neben ihr, area = Reichweite.
##   sit_hand_slam     Handschlag seitlich (links/rechts, Arme): Kreis neben Oberschenkel und Knie.
##   sit_hop           Po-Klatscher (gross): Kreis um die Sitzmitte.
##   sit_double_stomp  Doppelstampfer (gross): Kreis um die Fersen.
##   sit_clap          Handstampfer hinten (gross): Kreis um jede Hand, nur hinter der Sitzmitte.
##   crab_headbutt     Kopfstoss im Krebsstand gegen Luftschiffe (Zeppelin-Zerstoerer): ein Huellentreffer, kein
##                     Schaden, keine Ziele; area = Radius der Zone hinter dem Kopf (GOLEM_CRAB_AIR_BACK).
## Werte des normalen Golems bei 31,3 m (seiner ersten Sitzgroesse): Fuss-Stampfer 55 Schaden, 1,35 s, Radius
## 4,45 m; Bein strecken 75, 1,89 s; Handschlag seitlich 75, 1,59 s; Wischer 60, 1,3 s; Doppelstampfer 95,
## Handstampfer hinten 85; Po-Klatscher 1,27 s (Nutzervorgaben 2026-11-19).
const GOLEM_SIT_ATTACKS: Dictionary = {
	&"sit_stomp":        {damage = 60.0, category = &"slam",    targets = 100, cooldown = 1.4809, area = 4.4964},
	&"sit_kick":         {damage = 80.0, category = &"kick",    targets = 60,  cooldown = 1.9805, area = 2.5},
	&"sit_wipe":         {damage = 60.0, category = &"swat",    targets = 100, cooldown = 1.4306, area = 14.9787},
	&"sit_hand_slam":    {damage = 75.0, category = &"slam",    targets = 100, cooldown = 1.6484, area = 3.3131},
	&"sit_hop":          {damage = 2.0,  category = &"trample", targets = 200, cooldown = 1.4015, area = 6.3210},
	&"sit_double_stomp": {damage = 95.0, category = &"drum",    targets = 130, cooldown = 2.1529, area = 6.3356},
	&"sit_clap":         {damage = 90.0, category = &"drum",    targets = 130, cooldown = 2.0316, area = 5.7596},
	&"crab_headbutt":    {damage = 0.0,  category = &"swat",    targets = 0,   cooldown = 2.4477, area = 7.4074},
}
## SITZFAKTOREN (Nutzervorgabe 2026-11-17: im Sitzen greift es sich leichter an — schneller wieder,
## dafuer kleinere Flaechen): gelten fuer JEDEN Sitzangriff (auch den Kopfstoss), auf die Grundwerte der
## Tabelle; die Animation folgt der Abklingzeit. area skaliert Radien, Kegel-Reichweite und die Breite
## der Bein-Schneise (ihre Laenge haengt an Huefte und Schuhspitze); targets die Zielzahl.
const GOLEM_SIT_MULT_DAMAGE: float = 1.0
const GOLEM_SIT_MULT_COOLDOWN: float = 0.8   # 0,9 -> 0,85 -> 0,8 (Nutzervorgaben 2026-11-19)
const GOLEM_SIT_MULT_AREA: float = 1.0   # 0,9 -> 1,0 (Nutzervorgabe 2026-11-19)
## Zielzahl im Sitzen: Faktor auf den Zielanteil jedes Sitzangriffs, abgerundet (Nutzervorgabe 2026-11-19: +20 %,
## 2026-11-23: +30 %).
const GOLEM_SIT_MULT_TARGETS: float = 1.3
## SITZ-MODIFIKATOREN JE GOLEM (Nutzervorgabe 2026-11-19): veraendern die Sitzangriffe eines Golems
## unabhaengig von seiner Stufe — Faktoren auf Schaden, Abklingzeit und Flaeche (der Tempovorteil des
## Daemonengolems steckt schon in seinem Takt). Der Daemonengolem macht im Sitzen immer 30 % weniger Schaden
## (Nutzervorgabe 2026-11-22; gilt fuer alle Sitzangriffe der Tabelle, auch den Po-Klatscher).
const GOLEM_SIT_MOD: Dictionary = {damage = 1.0, cooldown = 1.0, area = 1.0}
const DEMON_GOLEM_SIT_MOD: Dictionary = {damage = 0.7, cooldown = 1.0, area = 1.0}
const GENESIS_GOLEM_SIT_MOD: Dictionary = {damage = 1.0, cooldown = 1.0, area = 1.0}
## =====================================================================================
## HANDSCHLAG (slam): sie bueckt sich und schlaegt beide Haende auf den Boden —
## Flaechenschaden RUNDHERUM. Kreis um den Punkt GOLEM_SLAM_FORWARD vor ihr (dort
## treffen die Haende auf: seit 2026-11-16 liegen beide Hand-Schuhe dicht nebeneinander
## auf diesem Punkt, im Clip 0,91 m bei 4 m Modellhoehe, also 1,2 m bei 5,25 m). 2,6 m
## Radius sind 21 m2, genau die Flaeche des alten Schlags (Hitbox 4x3 + Feld 3x3).
## Ausholzeit aus der GEBUECKTEN Haltung (Clip `slam_low`); bis 2026-11-16 waren es 0,8 s,
## das Buecken steckte im Angriff. Jetzt ist das Buecken der Haltungswechsel
## (GOLEM_STANCE_SWITCH_TIME 0,4 s), aus dem Stand dauert der erste Handschlag also 0,75 s.
## Abklingzeit 1,35 -> 1,25 s (Nutzer 2026-11-16).
const GOLEM_SLAM_FORWARD: float = 1.2
## HALTUNG (Nutzervorgabe 2026-11-15, gebaut 2026-11-16): der Golem steht ODER
## ist gebueckt.
##   STEHEND  — Tritt, Luftschlag, Laufen.
##   GEBUECKT — Handschlag und Trommeln; die kommen von dort schneller (kuerzere
##              Ausholzeit; der Handschlag kommt alle 1,25 s wieder,
##              das Trommeln im normalen Takt), aber er kann so weder laufen
##              noch treten.
## Der Wechsel dauert GOLEM_STANCE_SWITCH_TIME Sekunden mal Wurzel(Groesse),
## hoechstens GOLEM_STANCE_SWITCH_MAX — in der Zeit greift er nicht an und laeuft
## nicht. Er wechselt von selbst, nach dem ERWARTETEN SCHADEN (s.
## GOLEM_STRUCTURE_VALUE): er nimmt den Angriff mit dem meisten Schaden je
## Sekunde, und braucht der die andere Haltung, wechselt er. Ausserdem steht er
## auf, wenn ein Luftschiff in Schlagweite kommt oder er laufen muss.
## Freiwillige Wechsel fruehestens GOLEM_STANCE_MIN_TIME Sekunden nach dem
## letzten (sonst pendelte er); wer laufen MUSS, steht sofort auf.
## 0,45 -> 0,4 s bei Startgroesse (Nutzer 2026-11-16); mit der Wurzel der Groesse
## waechst es wie bisher: Stufe 6: 0,69 s, Stufe 7: 0,85 s, 100 m: 1,84 s.
const GOLEM_STANCE_SWITCH_TIME: float = 0.4
const GOLEM_STANCE_SWITCH_MAX: float = 2.0
const GOLEM_STANCE_MIN_TIME: float = 3.0
## SITZEN (Nutzervorgabe 2026-11-17, plans/10l_golem_sitting.md, erste Stufe): dritte
## Haltung fuer ALLE Golems ab GOLEM_SIT_MIN_HEIGHT Koerperhoehe, nur ueber die gebueckte
## erreichbar (stehen -> buecken -> sitzen und denselben Weg zurueck, endet stehend).
## NUR VON HAND (Taste V, Knopf in der Seitenleiste): nichts setzt sie von selbst hin
## oder laesst sie aufstehen, die KI nutzt es nicht. Solange sie sich setzt, sitzt oder
## aufsteht, nimmt sie keine Befehle an, laeuft nicht, greift nicht an (erste Stufe: es
## gibt noch keine Sitzangriffe), wird von anderen Golems nicht geschoben, trampelt und
## ebnet nicht ein; waechst sie, streckt sie sich nicht (kein Clip, sie bleibt sitzen).
## Hinsetzen und Aufstehen dauern je GOLEM_SIT_TIME Sekunden bei GOLEM_SIT_REF_HEIGHT,
## mal Wurzel(Hoehe / GOLEM_SIT_REF_HEIGHT), OHNE Obergrenze (Nutzer: erst ansehen;
## 80 m: 4,9 s; der Daemonengolem 15 % schneller). Die Clips sit_down / sit_up sind 1,5 s lang.
const GOLEM_SIT_MIN_HEIGHT: float = 30.0
const GOLEM_SIT_TIME: float = 3.0
const GOLEM_SIT_REF_HEIGHT: float = 30.0
## SITZFLAECHE: ein Rechteck unter dem Po (Haende und Fuesse zaehlen nicht), in Metern
## des 4-m-Modells — die Mitte GOLEM_SIT_SEAT_BACK hinter den Fuessen (gemessen am Clip
## sit_idle: Becken 1,3 m dahinter, Hueftgelenke 0,38 m auseinander), quer
## GOLEM_SIT_SEAT_WIDTH, laengs GOLEM_SIT_SEAT_LENGTH; skaliert wie das Modell (breit wie
## Modellbreite x Groesse — beim Daemonengolem also 25 % breiter). Bei 30 m: 5 x 5 m, 10,8 m
## hinter den Fuessen. Im Sitzen liegt der Standpunkt des Golems (Zielkreis,
## Auswahlkreis, Abstand der Golems) auf der Mitte dieser Flaeche.
const GOLEM_SIT_SEAT_BACK: float = 1.3
const GOLEM_SIT_SEAT_WIDTH: float = 0.6
const GOLEM_SIT_SEAT_LENGTH: float = 0.6
## Kein Gebaeude und keine Baustelle (gleich welchen Stamms) darf die Sitzflaeche
## beruehren, sie liegt ganz an Land. Ist ihr Platz belegt, sucht sie bis
## GOLEM_SIT_SEARCH_SHARE ihres Koerperradius daneben (und rueckt beim Buecken dorthin),
## sonst setzt sie sich nicht.
const GOLEM_SIT_SEARCH_SHARE: float = 0.5
## SITZSCHADEN: wer beim Aufsetzen unter der Sitzflaeche steht (alle Staemme), nimmt
## GOLEM_SIT_DAMAGE_MULT x Trampelschaden — sofort und dann alle
## GOLEM_SIT_DAMAGE_INTERVAL Sekunden, solange er noch darunter steht. Wer herauslaeuft,
## faellt heraus; wer spaeter darunter kommt, wird nicht getroffen. Die Flaeche waechst
## nicht mit, wenn sie im Sitzen groesser wird. Feindliche Bodenfahrzeuge darunter
## nehmen je Tick einen Treffer wie unter dem Trampeln. Eigene Opfer zaehlen nicht als Kill.
const GOLEM_SIT_DAMAGE_MULT: int = 4
const GOLEM_SIT_DAMAGE_INTERVAL: float = 5.0
## Im Sitzen ist sie das groessere Ziel: Zielradius mal diesem Faktor.
const GOLEM_SIT_TARGET_RADIUS_FACTOR: float = 1.6   # Nutzervorgabe 2026-11-20 (erst 2,0, dann 1,8)
## So viele Sekunden VOR dem Aufsetzen wechselt ihr Standpunkt (und mit ihm der
## Auswahlkreis) schon auf die Mitte der Sitzflaeche (Nutzer 2026-11-17); der
## Sitzschaden faellt erst beim Aufsetzen.
const GOLEM_SIT_SEAT_LEAD: float = 0.5
## HOEHE IM SITZEN (Nutzer 2026-11-17): die sitzende Figur liegt nie tiefer als der
## Boden unter Fuessen, Po und Haenden (sonst verschwanden Arme und Beine im Hang);
## hoeher darf sie liegen. Die Haende liegen GOLEM_SIT_HAND_BACK hinter und
## GOLEM_SIT_HAND_SIDE neben den Fuessen (Clip sit_idle, Metern des 4-m-Modells).
const GOLEM_SIT_HAND_BACK: float = 2.1
const GOLEM_SIT_HAND_SIDE: float = 0.7
## EINEBNEN BEIM HINSETZEN (Nutzer 2026-11-17): waehrend sie sich setzt, gleicht sich
## der Boden unter der ganzen sitzenden Figur — von GOLEM_SIT_LEVEL_FRONT vor bis
## GOLEM_SIT_LEVEL_BACK hinter den Fuessen, GOLEM_SIT_LEVEL_HALF_WIDTH zu jeder Seite
## (4-m-Modell) — an die Hoehe ihrer Fuesse an, gehoben wie gesenkt; ringsum eine
## begehbare Boeschung (GOLEM_FLATTEN_SLOPE). Gebaeude (mit einer Zelle Rand), das
## Ufer und der Meeresboden bleiben, nichts sinkt unter die Wasserlinie (wie beim
## Einebnen des Giganten). Die Figur ist bei 4 m Bauhoehe 2,6 m lang und 1,5 m breit.
## Seit 2026-11-18 (Nutzer) in zwei Teilen: beim Hinsetzen SOFORT der Auswahlkreis um die
## Sitzmitte (selection_ring_radius), im Sitzen dann NACH UND NACH das Rechteck der Figur in ihrer
## aktuellen Blickrichtung (dreht sie sich, wandert es mit) — alle GOLEM_FLATTEN_INTERVAL Sekunden
## hoechstens GOLEM_FLATTEN_RATE Meter je Sekunde auf die Fusshoehe vom Hinsetzen. NUR GESENKT (Nutzer
## 2026-11-18): liegt Gelaende tiefer als ihre Fuesse, bleibt es so.
const GOLEM_SIT_LEVEL_FRONT: float = 0.35
const GOLEM_SIT_LEVEL_BACK: float = 2.35
const GOLEM_SIT_LEVEL_HALF_WIDTH: float = 0.8
## LAGE UND FORM DER SITZANGRIFFE (Nutzervorgaben 2026-11-17/18; ihre Werte stehen in GOLEM_SIT_ATTACKS).
## Masse in Metern des 4-m-Modells, gemessen an den Clips (gymnastikschuh,
## golem_bewegung_niedlich_sitzen.mjs) gegen feet_point (den Ursprung des Modells; die Mitte der
## ruhenden Schuhe liegt 0,03 davor); das Spiel skaliert sie wie das Modell (model_scale() x
## size_factor()). Wer einen Clip aendert, misst sie nach.
## Ruhender Schuh: seine Mitte so weit neben feet_point, seine Ferse so weit dahinter.
const GOLEM_SIT_FOOT_SIDE: float = 0.245
const GOLEM_SIT_HEEL_BACK: float = 0.16
## Fuss-Stampfer: Aufschlag, wo der Schuh im Clip landet (seine Mitte so weit aussen / vorn gegen
## die Ruhelage); der Kreis reicht nicht hinter die Ferse des ruhenden Schuhs. Spieltest 2026-11-18
## (Nutzer): 0,5 m weiter hinten und 0,3 m kleiner, gemessen bei 31,3 m (bei 31,3 m 3,1 m vor den
## Fuessen, Radius 4,45 m).
const GOLEM_SIT_STOMP_LAND: Vector2 = Vector2(0.18, 0.353)
## Bein strecken: eine Schneise vom Koerper (Hueftgelenk, GOLEM_SIT_KICK_FROM hinter feet_point) nach
## vorn bis GOLEM_SIT_KICK_TO (die gestreckte Schuhspitze liegt bei 1,03; seit Spieltest 2026-11-18
## knapp darueber: 9,2 m vor den Fuessen bei 31,3 m), das Bein GOLEM_SIT_KICK_SIDE neben der Mitte;
## nach innen reicht sie bis zur Mitte, nach aussen bis zur Seite plus halber Beinbreite (area).
const GOLEM_SIT_KICK_SIDE: float = 0.18
const GOLEM_SIT_KICK_FROM: float = 1.25
const GOLEM_SIT_KICK_TO: float = 1.1724   # Schneise 5 % laenger (Nutzervorgabe 2026-11-20, vorher 1,057)
## Po-Klatscher: um die Mitte der Sitzflaeche. Waehrend sie sich dreht, greift sie nicht an, auch er nicht;
## eine Drehung beginnt erst, wenn kein Angriffsclip mehr laeuft (Nutzervorgabe 2026-11-19).
## Doppelstampfer: Kreis um eine Stelle so weit vor feet_point (negativ: dahinter; Nutzervorgabe
## 2026-11-17: "geht zu weit nach vorn, weiter nach hinten" — vorher 0,30 vor).
const GOLEM_SIT_DOUBLE_STOMP_LAND: float = -0.10
## Arm-Wischer: ein Kegel neben ihr auf seiner Seite, von der Mitte der Sitzflaeche aus, von
## GOLEM_SIT_WIPE_BACK_DEG hinter der Querrichtung (etwas hinter den Ruecken) nach vorn bis zum
## Becken: hoechstens GOLEM_SIT_WIPE_FRONT (Meter des 4-m-Modells) vor der Sitzmitte (Nutzerhinweis
## 2026-11-17: vorher reichte er bis zu den Beinen), die vordere Grenze um GOLEM_SIT_WIPE_FRONT_DEG
## nach vorn geneigt (Nutzervorgabe 2026-11-18: je Meter nach aussen tan(5 Grad) weiter vorn).
const GOLEM_SIT_WIPE_FRONT: float = 0.2
const GOLEM_SIT_WIPE_FRONT_DEG: float = 5.0
const GOLEM_SIT_WIPE_BACK_DEG: float = 30.0
## Handschlag seitlich (Clips sit_hand_slam_l/_r): die Schuh-Hand schlaegt aussen neben Oberschenkel
## und Knie auf — in den blinden Fleck vor dem Wischer und hinter dem Doppelstampfer. Aufschlagstelle
## (Sohlenmitte) seitlich / vor feet_point, an allen drei GLB gemessen (Golem 0,929 / -0,721, Daemon
## 0,932 / -0,663, Genesis 0,923 / -0,707).
const GOLEM_SIT_HAND_SLAM_LAND: Vector2 = Vector2(0.92, -0.70)
## Handstampfer hinten: Kreis um jede Hand (GOLEM_SIT_HAND_BACK / _SIDE), nur hinter der Mitte der
## Sitzflaeche (Rueckenbereich). Seit 2026-11-20 (Nutzervorgabe) liegen die beiden Kreise naeher zusammen als die
## Haende: ihr Seitenabstand ist GOLEM_SIT_CLAP_SIDE_SHARE des Seitenabstands der Haende (31,3 m: 4,6 statt
## 6,1 m) — weniger Ueberschneidung mit dem Arm-Wischer (20 -> 14 % der Kreisflaeche), Nahkampfring gleich.
const GOLEM_SIT_CLAP_SIDE_SHARE: float = 0.75
##
## Die grossen Sitzangriffe (Po-Huepfer, Doppelklatscher, Doppelstampfer) sind
## Flaechenangriffe: sie kommen erst in Frage, wenn sie mindestens so viele Feinde
## treffen (Vorschlag).
const GOLEM_SIT_BIG_MIN_TARGETS: int = 3
## DREHEN IM SITZEN: erreicht keines ihrer Glieder einen Feind, dreht sie sich zum
## naechsten in ihrem Aggro-Radius, wenn er mehr als GOLEM_SIT_TURN_MIN_DEG neben ihrer
## Blickrichtung liegt — mit der Sitz-Drehrate, um den Po; fertig bis auf
## GOLEM_SIT_TURN_DONE_DEG. Waehrend sie sich dreht, greift sie nicht an.
## Sitz-Drehrate (Nutzervorgabe 2026-11-19, ersetzt Anteil der Standrate + lineare Gerade): fest bei
## GOLEM_MAX_HEIGHT (80 m) GOLEM_SIT_TURN_RATE_AT_MAX_DEG, darunter und darueber mit der Wurzel der Groesse
## (Golem.sit_turn_rate_at: Rate x Wurzel(80 m / Hoehe)) — wie Aufstehen und Haltungswechsel. 30 m 45,9, 31,3 m 44,9,
## 50 m 35,5, 80 m 28,1, 100 m 25,1 Grad/s. Vorher linear von 99 (30 m) auf 31,2 (80 m): bei 30 m viel zu schnell.
## Drehclips im Sitzen und im Krebsgang laufen mit der Drehrate, aber hoechstens GOLEM_TURN_CLIP_MAX_LOOPS
## Durchlaeufe je Sekunde (Nutzervorgabe 2026-11-19: Animationsbremse; darueber rutschen die Glieder etwas).
const GOLEM_TURN_CLIP_MAX_LOOPS: float = 1.0   # Krebsgang; 2026-11-20: 1 je Sekunde (vorher 2)
## Im Sitzen (nicht im Krebsgang) hoechstens so viele Durchlaeufe des Drehclips je Sekunde (Nutzervorgabe 2026-11-20;
## der 2-s-Clip also hoechstens 3x; vorher galt auch hier GOLEM_TURN_CLIP_MAX_LOOPS).
const GOLEM_SIT_TURN_CLIP_MAX_LOOPS: float = 1.0   # 2026-11-20: 1 je Sekunde (vorher 1,5, davor 2)
const GOLEM_SIT_TURN_RATE_AT_MAX_DEG: float = 28.08   # -20 %, dann -10 % (2026-11-19; vorher 39 / 31,2)
## Wie stark die Sitz-Drehrate unter 80 m steigt: Rate x (80 m / Hoehe) hoch GOLEM_SIT_TURN_EXPONENT (Nutzervorgabe
## 2026-11-20: bei 30 m 20 % langsamer als mit der Wurzel, bei 80 m gleich; 0,5 + ln 0,8 / ln(80/30) = 0,2725).
## 30 m 36,7, 31,3 m 36,3, 50 m 31,9, 80 m 28,1, 120 m 25,1 Grad/s (vorher mit der Wurzel 45,9 / 44,9 / 35,5).
const GOLEM_SIT_TURN_EXPONENT: float = 0.1651   # 2026-11-20: bei 30 m noch einmal -10 % (vorher 0,2725)
const GOLEM_SIT_TURN_MIN_DEG: float = 20.0
const GOLEM_SIT_TURN_DONE_DEG: float = 3.0
## Drehen fuer einen besseren Angriff (Nutzervorgabe 2026-11-18): die Wahl rechnet auch die Plaene
## anderer Blickrichtungen (GOLEM_SIT_TURN_PLAN_HEADINGS Richtungen rundum, mindestens
## GOLEM_SIT_TURN_MIN_DEG daneben) und rechnet die Drehzeit wie im Stand als Vorlauf an, verteilt auf
## GOLEM_SIT_TURN_PLAN_ATTACKS Angriffe. Ist ein gedrehter Plan mehr wert als der jetzige, dreht sie
## sich. Je Ueberlegung (alle 0,25 s) werden GOLEM_SIT_TURN_PLAN_PER_THINK Richtungen gerechnet, eine
## Runde dauert also rund 1 s (Rechenzeit); waehrenddessen greift sie normal an.
const GOLEM_SIT_TURN_PLAN_ATTACKS: int = 3
## Gegen grundloses Hin- und Herdrehen (Bugmeldung 2026-11-18): ein gedrehter Plan muss mindestens so viel
## mehr bringen (mit der Drehzeit schon eingerechnet).
const GOLEM_SIT_TURN_PLAN_MARGIN: float = 1.2
const GOLEM_SIT_TURN_PLAN_HEADINGS: int = 16
const GOLEM_SIT_TURN_PLAN_PER_THINK: int = 4
## TERRAIN BEIM SITZEN UND DREHEN (Nutzervorgabe 2026-11-18): Fuesse und Haende muessen auf Boden aufsetzen
## (kein Void), und von der Sitzmitte bis zu jedem Aufsetzpunkt darf keine Klippe liegen, die sie beim
## Laufen nicht nehmen koennte (Golem.giant_line_clear, GOLEM_GIANT_STEP_SHARE); Wasser zaehlt nicht.
## Sie setzt sich nur so hin; im Sitzen dreht sie sich nur ueber Richtungen, in denen das gilt (geprueft alle
## GOLEM_SIT_TURN_SAMPLE_DEG Grad) — notfalls den laengeren Weg herum; ist die Richtung gar nicht erreichbar,
## dreht sie sich nicht dorthin.
const GOLEM_SIT_TURN_SAMPLE_DEG: float = 10.0
## KREBSGANG (Nutzervorgabe 2026-11-18, plans/10l_golem_sitting.md): ist der Schalter "Stationaer" aus,
## krabbelt eine sitzende Golemin auf allen vieren (Fuesse voran) — fuer Bewegungs- und Angriffsbefehle
## und von selbst zu Feinden im Aggro-Radius, die im Sitzen nichts erreicht. Tempo GOLEM_CRAB_SPEED_SHARE
## des Laufens (Nutzer: ein Drittel; 2026-11-19: 40 %), Drehrate wie im Sitzen (Nutzervorgabe 2026-11-18; vorher ein Drittel der Stand-Drehrate).
## Aufrichten (crab_up) und Absetzen (crab_down) dauern je GOLEM_CRAB_SWITCH_TIME bei
## GOLEM_SIT_REF_HEIGHT, mal Wurzel(Hoehe / GOLEM_SIT_REF_HEIGHT) wie das Hinsetzen (Clips 0,6 s; Nutzervorgabe
## 2026-11-19: 1,0 s bei 30 m, vorher 1,2 s).
const GOLEM_CRAB_SPEED_SHARE: float = 0.5   # 50 % (Nutzervorgabe 2026-11-20, vorher 40 %)
const GOLEM_CRAB_SWITCH_TIME: float = 1.0
## Koerper im Krebsstand (Meter des 4-m-Modells, gemessen von der Sitzmitte): Kollisions- und
## Trefferkreis mit GOLEM_CRAB_BODY_RADIUS (deckt Schuhspitzen und Haende ab; Nutzer: groesser als im
## Stand, anfaellig fuer Angriffe). Fuesse GOLEM_CRAB_FOOT_FORWARD weiter vorn, Haende
## GOLEM_CRAB_HAND_BACK weiter hinten als im Sitz (Clip, LIESMICH_POPULOUS). Getrampelt wird nur unter
## den vier Gliedern, je ein Kreis mit GOLEM_CRAB_LIMB_RADIUS (Schaetzwert); die Zielobergrenze des
## Trampelns gilt fuer alle vier zusammen.
const GOLEM_CRAB_BODY_RADIUS: float = 1.55
const GOLEM_CRAB_FOOT_FORWARD: float = 0.13
const GOLEM_CRAB_HAND_BACK: float = 0.21
const GOLEM_CRAB_LIMB_RADIUS: float = 0.3
## Steht sie so lange im Krebsstand, ohne zu krabbeln, und ist nichts in ihrer Aggro-Reichweite zum
## Angreifen (Einheit am Boden oder Luftschiff), setzt sie sich hin (Nutzervorgabe 2026-11-18).
const GOLEM_CRAB_IDLE_SIT_TIME: float = 4.0
## Geduld (Spieltest 2026-11-18: sie stand fuer einen Feind knapp ausser Reichweite auf und setzte sich gleich
## wieder, weil er herankam): fuer eine Einheit, die sie durch Drehen oder ein kurzes Stueck erreichen koennte
## (innerhalb des Suchradius der Sitzangriffe), steht sie erst auf, wenn sie so lange nichts erreicht hat.
## Luftschiffe, befohlene Ziele, weiter entfernte Einheiten und Gebaeude: sofort.
const GOLEM_CRAB_PATIENCE: float = 3.0
## Herankommende abwarten (Nutzermeldung 2026-11-19: sie stand fuer einen Feind knapp ausserhalb des Suchradius auf,
## krabbelte ihm entgegen und setzte sich, sobald er ankam, 5 s ohne Angriff): kommt eine feindliche Einheit in
## ihrem Aggro-Radius naeher (je Blick, alle 0,25 s, um mindestens so viele Meter), steht sie gar nicht erst auf,
## auch nicht fuer ein Luftschiff. Befohlene Ziele gelten weiter sofort.
const GOLEM_CRAB_CLOSING_MIN: float = 0.05
## Krabbelt sie zu einer Einheit, setzt sie sich erst, wenn diese GOLEM_CRAB_REACH_DEPTH der Sitzlaenge
## (Fuesse bis Sitzmitte) innerhalb einer Zone liegt — nicht schon am Rand (sonst war sie nach einem Schritt oder
## einem Tritt wieder draussen und sie stand gleich wieder auf; Spieltest 2026-11-18). Nutzervorgabe 2026-11-19: 30 % statt 20 %.
const GOLEM_CRAB_REACH_DEPTH: float = 0.3
## Im Krebsgang krabbelt sie auch rueckwaerts (Kopf voran, Nutzervorgabe 2026-11-18; beim Laufen nicht), gleich
## schnell: sie nimmt die Richtung, die weniger Drehung kostet — ausser ihr Ziel verlangt eine bestimmte
## Blickrichtung (Luftschiff: Ruecken zum Schiff).
## Sitzend: haengt eine Drehung GOLEM_SIT_TURN_STALL_TIME fest (der Koerper kommt nicht voran) oder dreht sie
## sich eine volle Runde ohne Angriff, bricht sie ab und dreht GOLEM_SIT_TURN_BLOCK_TIME nicht neu (Bugfix).
const GOLEM_SIT_TURN_STALL_TIME: float = 2.0
const GOLEM_SIT_TURN_BLOCK_TIME: float = 3.0
## ZEPPELIN-ZERSTOERER (Nutzervorgabe 2026-11-18): der einzige Weg, aus dem Sitzen ein Luftschiff zu
## treffen — nur im Krebsstand, Zielbereich hinter dem Kopf: ein Kreis (Radius und Abklingzeit: Zeile
## crab_headbutt in GOLEM_SIT_ATTACKS) um den Punkt GOLEM_CRAB_AIR_BACK hinter der Sitzmitte (Meter des
## 4-m-Modells, flach gemessen; Vorschlag). Wirkung wie der Luftschlag im Stand: ein Huellentreffer je Schlag.
## Clip "crab_headbutt" (Kopfstoss nach hinten, 1,0 s), Aufschlag bei GOLEM_CRAB_AIR_IMPACT (Werkstatt: 0,4 s); das
## Spiel spielt ihn so schnell, dass der Aufschlag auf die Ausholzeit faellt.
## Nutzervorgabe 2026-11-18 (Spieltest): weiter nach hinten, 20 % kleiner — vorher 1,6 / 1,0; die Zone
## beginnt jetzt an der Spitze des Kopf-Schuhs beim Kopfstoss.
const GOLEM_CRAB_AIR_BACK: float = 2.2
const GOLEM_CRAB_AIR_IMPACT: float = 0.4
## STRECKEN BEIM WACHSEN (Nutzer 2026-11-16): bei jedem Stufenaufstieg und jedem
## Wachstumsschritt nach Stufe 7 reckt sich der Golem einmal (Clip "grow", Sound
## "golem_grow"). Das kostet GOLEM_GROW_TIME Sekunden, in denen er weder
## angreift noch laeuft; er steht danach (aus der gebueckten Haltung richtet er
## sich dabei auf) und darf sofort weiter angreifen — auch sich sofort wieder
## buecken. Eine laufende Angriffsanimation wird vorher zu Ende gespielt, und
## solange das Strecken aussteht, beginnt er keinen neuen Angriff.
## Seit 2026-11-16 (Nutzer) eine ganze Sekunde statt einer halben; der Clip ist
## ebenso lang (Golem.GROW_CLIP_LENGTH).
const GOLEM_GROW_TIME: float = 1.0
## Wachstumssounds (Nutzervorgabe 2026-12-06): beim Strecken spielt ZUERST golem_grow_deep,
## tiefer je groesser sie ist, und GOLEM_GROW_SFX_DELAY Sekunden spaeter golem_grow in normaler
## Tonhoehe — beide duerfen sich ueberlappen. Die Tonhoehe des ersten ist 1 bis zur Startgroesse
## (GOLEM_HEIGHT) und faellt dann mit dem Logarithmus der Hoehe (jede Verdopplung gleich viel
## tiefer) bis GOLEM_GROW_PITCH_AT_LOW (0,5 = eine Oktave) bei GOLEM_GROW_PITCH_LOW_HEIGHT (120 m,
## so gross wird nur der Daemonengolem); darueber nicht tiefer. Gilt fuer alle drei Golems.
const GOLEM_GROW_SFX_DELAY: float = 0.5
const GOLEM_GROW_PITCH_AT_LOW: float = 0.5
const GOLEM_GROW_PITCH_LOW_HEIGHT: float = 120.0
## ... bei Startgroesse (GOLEM_HEIGHT); groesser dauert es laenger, leicht exponentiell bis
## GOLEM_GROW_TIME_MAX bei GOLEM_GROW_TIME_MAX_HEIGHT (Nutzervorgabe 2026-11-18: am Anfang wenig, 120 m: 4 s):
## GOLEM_GROW_TIME x (MAX / GROW_TIME) hoch ((Hoehe - GOLEM_HEIGHT) / (MAX_HEIGHT - GOLEM_HEIGHT)). Fuer alle
## Golems gleich (kein Tempobonus des Daemons), im Stehen und im Sitzen.
const GOLEM_GROW_TIME_MAX: float = 4.0
const GOLEM_GROW_TIME_MAX_HEIGHT: float = 120.0
## ANGRIFFSWAHL NACH SCHADEN (Nutzer 2026-11-16, ersetzt die festen Zielzahlen
## 3 / 5 / 2): fuer Tritt, Handschlag und Trommeln wird gerechnet, was der Angriff
## JETZT treffen wuerde (dieselbe Flaeche, dieselbe Zielobergrenze wie beim
## Aufschlag) —
##   Wert = Summe ueber die getroffenen Einheiten von min(Schaden, deren Leben)
##          + GOLEM_STRUCTURE_VALUE je getroffenem Gebaeude/Fahrzeug
##   Zeit = Abklingzeit des Angriffs
##          + Haltungswechsel / GOLEM_STANCE_PLAN_ATTACKS, wenn er dafuer die
##            Haltung wechseln muesste (der Wechsel lohnt sich ueber mehrere
##            Angriffe, deshalb nur anteilig)
## und der Angriff mit dem hoechsten Wert / Zeit gewinnt. Gleichstand: der Angriff
## der aktuellen Haltung, sonst der Tritt. "min(Schaden, Leben)" heisst: gegen
## fast tote Ziele zaehlt kein Ueberschaden — dort gewinnt der schnelle
## Handschlag, gegen gesunde das staerkere Trommeln.
## Ein Gebaeude oder Fahrzeug nimmt je Angriff eine Stufe, egal von welchem; es
## zaehlt deshalb fuer alle gleich viel (etwa ein Einheitentreffer).
##
## PLAENE (2026-11-16, mit dem Sprung): dieselbe Rechnung, als Plan gelesen —
## "Einleitung + GOLEM_STANCE_PLAN_ATTACKS Angriffe", gewertet nach Schaden je
## Sekunde ueber den ganzen Plan:
##   ohne Einleitung:   der Angriff der aktuellen Haltung (Wert / Abklingzeit)
##   Haltungswechsel:   kostet die Wechselzeit und bringt nichts; danach die
##                      Angriffe der anderen Haltung (das ist die Formel oben)
##   SPRUNG (stehend):  kostet seine Abklingzeit und bringt seinen eigenen
##                      Schaden; danach ist sie gebueckt und schlaegt Handschlag
##                      oder Trommeln — oder sie richtet sich auf (Abklingzeit
##                      bzw. Clip + Wechselzeit, je nachdem was laenger ist) und
##                      tritt weiter.
## Der Sprung wird nur erwogen, wenn er selbst etwas trifft (Golem.stomp_plan_value).
const GOLEM_STRUCTURE_VALUE: float = 30.0
## In der Angriffswahl (Stand und Sitz) zaehlt ein Gebaeudetreffer GOLEM_BUILDING_VALUE_SHARE dessen, was derselbe
## Treffer gegen eine Einheit zaehlt (Nutzervorgabe 2026-11-18: halb so viel), hoechstens so viel, wie das Gebaeude
## noch an Lebenspunkten hat — unabhaengig davon, wie viel Schaden es wirklich nimmt (GOLEM_BUILDING_DAMAGE_SHARE).
const GOLEM_BUILDING_VALUE_SHARE: float = 0.5
const GOLEM_STANCE_PLAN_ATTACKS: int = 3
## TRITT (kick): ein Fussballtritt nach vorn — Schaden in einer SCHNEISE:
## so breit wie in der Angriffstabelle, von der Riesin GOLEM_KICK_LENGTH nach vorn (9 m2,
## weniger als die Haelfte des Handschlags). Dafuer mehr Schaden und VIEL
## Rueckstoss: JEDER Ueberlebende fliegt in Trittrichtung davon.
## 2026-11-15 (Nutzer): die Schneise reicht auch nach HINTEN — das Bein holt aus.
## Vorn 15 % kuerzer (5,0 -> 4,25 m), dafuer GOLEM_KICK_BACK_SHARE (70 %) der
## vorderen Laenge auch hinter ihr: 1,8 x 7,2 m = 13 m2. Wer hinten getroffen
## wird, fliegt nach hinten weg.
const GOLEM_KICK_LENGTH: float = 4.25
const GOLEM_KICK_BACK_SHARE: float = 0.7
## Wurf des Tritts (waagerecht / senkrecht, m/s): dreimal so weit wie der Wurf
## des Handschlags (GOLEM_LIFT_PUSH). Wer geworfen wird, entscheidet seit
## 2026-11-16 die Groesse (GOLEM_KNOCK_*).
const GOLEM_KICK_PUSH: float = 9.0
const GOLEM_KICK_UP: float = 5.5
## GRUNDTAKT: der Takt beim Grundwert (2,0 -> 1,8 s, Nutzervorgabe 2026-09-09). Die Abklingzeiten
## und Ausholzeiten der Angriffstabelle gelten bei diesem Takt; mit der Groesse waechst er bis
## GOLEM_STRIKE_COOLDOWN_MAX (Golem.strike_cooldown) und alle Zeiten im selben Verhaeltnis.
const GOLEM_STRIKE_COOLDOWN: float = 1.8
## RUECKSTOSS NACH GROESSE (Nutzervorgabe 2026-11-16, ersetzt "Tritt wirft jeden,
## Handschlag 30 % Hochwirbeln / 30 % Rollen"): ob ein Ueberlebender geworfen oder
## gerollt wird, haengt an der KOERPERHOEHE. Unter GOLEM_KNOCK_MIN_HEIGHT (8 m) bei
## allem 0 %. Ab 8 m steigt jede Chance stufenweise — die erste Stufe gilt ab genau
## 8 m, jede weitere nach ihrer Schrittweite:
##   Tritt wirft         +10 % je 5 m   (8 m 10 %, 13 m 20 % ... ab 53 m jeden)
##   Handschlag wirft     +8 % je 10 m  (8 m 8 %, 18 m 16 % ... ab 48 m 40 %, Grenze)
##   Handschlag rollt     +8 % je 10 m  (ebenso, Grenze 40 %)
##   Trommeln             wirft nie; rollt +8 % je 10 m, ohne eigene Grenze
##                        (98 m 80 %, ab 128 m jeden — der Daemonengolem)
##   Sprung               wirft und rollt nie (wie bisher)
## Beim Handschlag wird EINMAL gewuerfelt: unter der Wurfchance fliegt das Opfer,
## darueber bis Wurf + Roll rollt es, sonst nimmt es nur den Schaden. Beim
## Trommeln gilt das nur fuer den letzten der drei Schlaege (wie bisher). Wie weit
## geworfen und gerollt wird, bleibt fest (GOLEM_KICK_PUSH/_UP, GOLEM_LIFT_PUSH/_UP,
## GOLEM_ROLL_DURATION/_SPEED). Golem.knock_chance rechnet die Treppe.
const GOLEM_KNOCK_MIN_HEIGHT: float = 8.0
const GOLEM_KICK_THROW_STEP_M: float = 5.0
const GOLEM_KICK_THROW_PER_STEP: float = 0.10
const GOLEM_KICK_THROW_MAX: float = 1.0
const GOLEM_SLAM_LIFT_STEP_M: float = 10.0
const GOLEM_SLAM_LIFT_PER_STEP: float = 0.08
const GOLEM_SLAM_LIFT_MAX: float = 0.4
const GOLEM_SLAM_ROLL_STEP_M: float = 10.0
const GOLEM_SLAM_ROLL_PER_STEP: float = 0.08
const GOLEM_SLAM_ROLL_MAX: float = 0.4
const GOLEM_DRUM_ROLL_STEP_M: float = 10.0
const GOLEM_DRUM_ROLL_PER_STEP: float = 0.08
const GOLEM_DRUM_ROLL_MAX: float = 1.0
## Wurfstaerke des Handschlags (waagerecht / senkrecht, m/s) — deutlich schwerer
## als der Feuerkrieger-Uppercut (1,2 / 3,0).
const GOLEM_LIFT_PUSH: float = 3.0
const GOLEM_LIFT_UP: float = 4.5
const GOLEM_ROLL_DURATION: float = 1.0
const GOLEM_ROLL_SPEED: float = 4.0
## Gebaeudestufen je Angriff auf jedes feindliche Gebaeude in der Wirkflaeche
## (Handschlag und Tritt gleich).
const GOLEM_BUILDING_STAGES: int = 1
## GEBAEUDESCHADEN DER GOLEMS (Nutzervorgabe 2026-11-18, alle Angriffe aller Golems, im Stand und im Sitzen):
## nicht mehr eine Zerstoerungsstufe je Treffer, sondern Lebenspunkte wie bei allen anderen Angreifern — die
## Stufe faellt erst, wenn genug Schaden beisammen ist. Ein Treffer nimmt einem Gebaeude so viel, wie er einer
## Einheit naehme, mal diesem Anteil (abgerundet, mindestens 1); das Trommeln mit jedem seiner drei Schlaege.
## In der Wahl zaehlt ein Gebaeude mit diesem Schaden (hoechstens seinen Restlebenspunkten) statt pauschal
## GOLEM_STRUCTURE_VALUE. Auch das Trampeln: ein Gebaeude unter ihr nimmt je GOLEM_TRAMPLE_BUILDING_INTERVAL die
## Haelfte des Trampelschadens (Nutzervorgabe 2026-11-18).
const GOLEM_BUILDING_DAMAGE_SHARE: float = 0.5
const GOLEM_LIFETIME: float = 180.0
## 3 -> 6 s nach dem ersten Spieltest.
const GOLEM_LIFE_PER_KILL: float = 6.0
## Je Kill heilt der Golem um GOLEM_HP_PER_KILL (Nutzervorgabe 2026-09-09) UND
## seine Lebensobergrenze steigt um GOLEM_MAX_HP_PER_KILL (2026-11-15) — bis
## hoechstens GOLEM_MAX_HP_CAP (flat 1000, Nutzervorgabe; nach 40 Kills erreicht,
## auf Stufe 7 gilt sie in jedem Fall). Nach Stufe 7 hebt jeder WACHSTUMSSCHRITT
## sie um GOLEM_GROWTH_MAX_HP (2026-11-17: 18 statt 7, am 80-m-Ende 1378). Die Obergrenze GILT: Kill-Heilung und
## Dauerheilung enden an ihr — sonst heilte er sich passiv unendlich hoch.
## Als Kill zaehlt auch ein vom Golem zerstoertes GEBAEUDE.
## Nutzervorgabe 2026-11-18: je Kill 15 statt 10 Leben sofort; Stufe 7 hebt die Obergrenze um
## GOLEM_GIANT_MAX_HP ueber die 1000, jede Wachstumsstufe danach um GOLEM_GROWTH_MAX_HP (30 statt 18) und
## die Dauerheilung um GOLEM_GROWTH_REGEN; bei 80 m kommen GOLEM_FULL_SIZE_MAX_HP dazu (und weiter
## GOLEM_FULL_SIZE_REGEN). 80 m: 1000 + 30 + 21 x 30 + 100 = 1760 LP, 21 + 21 + 3 = 45 LP/s.
## Nutzervorgabe 2026-11-19: Stufe 7 und jede Wachstumsstufe +40 LP (statt 30), jede Wachstumsstufe +3 LP/s
## (statt 1); bei 80 m +120 LP (statt 100) und +10 LP/s (statt 3) (das Ziel mehr, GOLEM_FULL_SIZE_TARGETS, seit 2026-11-23 nicht mehr).
## 80 m: 1000 + 40 + 21 x 40 + 120 = 2000 LP, 6 + 21 + 21 x 3 + 10 = 100 LP/s, 8 + 21 + 1 = 30 Ziele.
const GOLEM_HP_PER_KILL: int = 15
const GOLEM_MAX_HP_PER_KILL: int = 5
const GOLEM_MAX_HP_CAP: int = 1000
const GOLEM_GIANT_MAX_HP: int = 40
const GOLEM_GROWTH_MAX_HP: int = 40
const GOLEM_GROWTH_REGEN: float = 3.0
const GOLEM_FULL_SIZE_MAX_HP: int = 120
## Der AUSGEWACHSENE Golem (80 m) heilt noch einmal so viel Leben je Sekunde
## mehr (Nutzer 2026-11-16: 21 -> 24; 2026-11-19: 10 statt 3).
const GOLEM_FULL_SIZE_REGEN: float = 10.0
## Nutzervorgabe 2026-11-18: jeder Golem (alle drei) hat von Anfang an GOLEM_BASE_REGEN Leben je Sekunde
## Dauerheilung, auch im Kampf — die Stufenboni kommen darauf. Die Erholung gewoehnlicher Einheiten
## (REGEN_RATE nach REGEN_DELAY ohne Kampf) gilt fuer Golems dafuer nicht mehr (Golem._tick_regen).
const GOLEM_BASE_REGEN: float = 6.0
## STUFENHEILUNG (Nutzervorgabe 2026-12-11): je Stufenaufstieg heilen Golemin (Stufen 1-7 und die
## Wachstumsstufen danach, nicht die Overdrive-Schritte) und Genesisgolemin (Stufen aus Braves, NICHT das
## graduelle Holzwachstum) so viel sofort, nach dem Anheben der Lebensobergrenze. Die Daemonengolemin hat
## ihre eigene (DEMON_GOLEM_GROWTH_HEAL*).
const GOLEM_STAGE_HEAL: int = 100
## STUFEN (Nutzervorgabe 2026-11-15): der Golem beginnt auf Stufe 0 und steigt
## nach GOLEM_LEVEL_KILLS Kills je Stufe auf (s. dort), bis Stufe
## GOLEM_FINAL_BONUS_LEVEL (6). Je Stufe:
##   + GOLEM_LEVEL_LIFETIME Sekunden Lebenszeit (einmalig beim Aufstieg),
##   + GOLEM_LEVEL_REGEN Leben je Sekunde Dauerheilung (Stufe 1: 3/s, Stufe 6: 18/s)
##     bis zur Lebensobergrenze,
##   GOLEM_LEVEL_GROWTH groesser als auf der Stufe davor (aufgezinst: 1,2 hoch
##     Stufe — Stufe 6 ist das 2,99-Fache, 15,7 m),
##   GOLEM_LEVEL_REACH_GROWTH mehr Reichweite, Handschlag-Radius und Schneise als
##     auf der Stufe davor (aufgezinst: 1,1 hoch Stufe — Stufe 6: 1,77-fach).
##     Bewusst langsamer als die Koerpergroesse (Nutzervorgabe),
##   + GOLEM_LEVEL_DAMAGE Schaden auf Handschlag, Tritt und Trampeln.
## Tempo: GOLEM_SPEED * Wurzel(Groessenfaktor) — die Schritte werden laenger, die
## Schrittfolge etwas ruhiger (Stufe 6: 6,05 m/s).
## DIE ENDBONI gibt es ab Stufe GOLEM_FINAL_BONUS_LEVEL (6): keine
## Lebenszeitbegrenzung mehr, und er jagt Luftschiffe (Luftschlag swat, s. GOLEM_STAND_ATTACKS).
##
## STUFE 7, der GIGANT (Nutzervorgabe 2026-11-15, 2026-11-17 neu): 20 weitere
## Kills nach Stufe 6, also 62 insgesamt. Der Koerper waechst noch einmal um
## GOLEM_TOP_LEVEL_GROWTH (20 %: 3,58-fach, 16,9 m), Reichweite und Wirkflaechen
## um GOLEM_TOP_LEVEL_REACH_GROWTH (10 %: 1,95-fach), die Dauerheilung wie gehabt
## um 3/s (21/s), der Schaden wie jede Stufe um +5 (+35), das Tempo folgt der
## Groesse. Und: wo der Gigant steht, wird der Boden EBEN — auf die tiefste Stelle
## unter seinem Koerper (s. GOLEM_FLATTEN_*). (Bis 2026-11-17: 45 Kills, +50 %
## Koerper, +25 % Flaechen, kein Schaden.)
## Kills, die jede Stufe ZUSAETZLICH zur vorigen braucht (Index 0 = Stufe 1).
## Nutzervorgabe 2026-11-15 (vorher 6 je Stufe und 50 fuer Stufe 7): 5, 6, 7, -, 8,
## 9, 45. Fuer Stufe 4 war kein Wert genannt — angenommen ist 7 (wie Stufe 3).
## Stufe 7 seit 2026-11-17 nach 20 statt 45 Kills.
## Aufsummiert: Stufe 1 nach 5, 2 nach 11, 3 nach 18, 4 nach 25, 5 nach 33,
## 6 nach 42, 7 nach 62 Kills.
const GOLEM_LEVEL_KILLS: Array[int] = [5, 6, 7, 7, 8, 9, 20]
## ZIELOBERGRENZE (Nutzervorgabe 2026-11-15): gegen dichte Nahkampfhaufen
## eskalierte der Flaechenschaden. Jeder Schadenstick des Golems — Handschlag,
## Tritt, und beim Trampeln je Sekunde — trifft hoechstens so viele Ziele
## (Index = Stufe; fuer Stufe 6 war kein Wert genannt, angenommen 8 wie davor
## und danach). Nach Stufe 7 kommen je Wachstumsschritt GOLEM_GROWTH_TARGETS_PER_STEP dazu (2026-11-17: einer,
## seit 2026-11-19: zwei; 80 m: 51). Einheiten gehen vor Fahrzeugen und
## Gebaeuden, die naechsten zuerst; das Ziel, das er gerade angreift, wird immer
## getroffen und zaehlt mit.
const GOLEM_MAX_TARGETS: Array[int] = [5, 6, 6, 6, 7, 8, 8, 8]
## ZIELZAHL JE ANGRIFF (Nutzer 2026-11-16, ersetzt GOLEM_KICK_TARGETS_LESS "der
## Tritt trifft eines weniger"): GOLEM_MAX_TARGETS ist die GRUNDZAHL. Jeder
## Angriff trifft einen Anteil davon (Prozent, ABGERUNDET, mindestens 1):
## (Spalte targets der Angriffstabelle):
##   Handschlag und Trampeln  100 %   (Stufe 0-7: 5 / 6 / 6 / 6 / 7 / 8 / 8 / 8)
##   Tritt                     60 %   (40 % weniger:  3 / 3 / 3 / 3 / 4 / 4 / 4 / 4)
##   Trommeln                 125 %   (je Schlag:     6 / 7 / 7 / 7 / 8 / 10 / 10 / 10)
##   Sprung                   200 %   (              10 / 12 / 12 / 12 / 14 / 16 / 16 / 16;
##                                     doppelt so viele wie das Trampeln, Nutzer 2026-11-16 —
##                                     vorher 150 %)
## Golem.max_targets_of(). Bei 80 m (Grundzahl 39): Tritt 23 / Trommeln 48 / Sprung 78.
## Ziele je Wachstumsstufe nach Stufe 7, aufsummiert und abgerundet (Nutzervorgabe 2026-11-23: 1,5 statt 2;
## 2026-11-19: 2 statt 1; 80 m: 8 + floor(21 x 1,5) = 39, vorher 51).
const GOLEM_GROWTH_TARGETS_PER_STEP: float = 1.5
## Der ausgewachsene Golem (80 m) trifft so viele Ziele mehr (Nutzervorgabe 2026-11-23: entfaellt, vorher 1).
const GOLEM_FULL_SIZE_TARGETS: int = 0
const GOLEM_MAX_LEVEL: int = 7
const GOLEM_FINAL_BONUS_LEVEL: int = 6
const GOLEM_TOP_LEVEL_GROWTH: float = 0.2
const GOLEM_TOP_LEVEL_REACH_GROWTH: float = 0.1
## Einebnen unter dem Giganten (Stufe 7): alle GOLEM_FLATTEN_INTERVAL Sekunden
## wird geprueft; liegt unter seinem Koerper mehr als GOLEM_FLATTEN_MIN_SPREAD
## Hoehenunterschied, senkt sich alles dort auf die tiefste Stelle. Ringsum
## bleibt eine BEGEHBARE Boeschung stehen (hoechstens GOLEM_FLATTEN_SLOPE Meter
## Anstieg je Meter), sonst graebe er sich in eine Grube mit Steilwaenden ein,
## aus der er selbst nicht mehr herauskaeme. Es wird nur gesenkt, nie gehoben.
## Seit 2026-11-18 (Nutzer) ebnen ALLE Golems erst ab GOLEM_FLATTEN_MIN_HEIGHT Koerperhoehe ein
## (Golem ab 31,3 m statt Stufe 7, Daemon ab 32 m, Genesis ab 33 m statt Stufe 4).
const GOLEM_FLATTEN_MIN_HEIGHT: float = 30.0
const GOLEM_FLATTEN_INTERVAL: float = 0.6
const GOLEM_FLATTEN_MIN_SPREAD: float = 0.25
const GOLEM_FLATTEN_SLOPE: float = 1.0
const GOLEM_FLATTEN_DURATION: float = 0.5
## ...und ALLMAEHLICH (Nutzer 2026-11-15: schlagartig war es zu stark): der
## Boden sinkt hoechstens so viele Meter je Sekunde. Ein 2 m hoher Buckel unter
## ihm braucht damit 20 s; wer nur durchlaeuft, hinterlaesst kaum eine Spur.
## 0,25 -> 0,1 m/s (Nutzer, selber Tag: noch langsamer).
const GOLEM_FLATTEN_RATE: float = 0.1
## Das Einebnen senkt NIE unter die Wasserlinie: tiefer als so viele Meter ueber
## TerrainData.SEA_LEVEL geht kein Punkt (Land bleibt Land, niemand ertrinkt
## durch den Giganten), und Gelaende, das schon darunter liegt (Meeresboden),
## wird gar nicht angefasst — weder gesenkt noch gehoben.
const GOLEM_FLATTEN_ABOVE_WATER: float = 0.15
## SCHUTZZONE um Gebaeude (Nutzer 2026-12-06): die Gelaendeaenderungen der Golems (Einebnen im
## Stehen und im Sitzen) lassen um JEDES Gebaeude — eigene wie gegnerische, sonst waeren gegnerische
## viel zu leicht zu zerstoeren — eine Zone stehen: die Grundflaeche mit GOLEM_LEVEL_GUARD_SCALE-facher
## Breite und Tiefe, mittig (Huette 4x4 -> 8x8, Tempel 6x6 -> 12x12), mindestens eine Zelle Rand.
## Vorher im Sitzen nur Grundflaeche + 1 Zelle, im Stehen gar keine.
const GOLEM_LEVEL_GUARD_SCALE: float = 2.0
## Grenze der Golem-Einebnung (Nutzer 2026-12-06: "jetzt werden auch riesige Klippen eingeebnet"):
## sie betrifft nur Gelaende, das hoechstens so viele Meter ueber dem Einebnungspunkt liegt (im
## Stehen die tiefste natuerliche Stelle unter ihm, im Sitzen die Fusshoehe). Was hoeher liegt, bleibt.
const GOLEM_LEVEL_MAX_SPAN: float = 4.0
## Ein Golem (auch der Daemon) ertrinkt bei Gelaendeaenderungen erst, wenn der
## Boden unter ihm so viele Meter unter der Wasserlinie liegt - tiefer, als eine
## begehbare Uferzelle je reicht (0,75 m). Am Ufer entlangwaten ist damit sicher,
## Land unter ihm versenken (Sink: 3 m) toetet ihn weiter (Bugfix 2026-11-16).
const GOLEM_DROWN_DEPTH: float = 0.8
## Zielradius des Golems (und des Daemons) als Anteil am Radius seines Auswahlkreises
## (Nutzervorgabe 2026-11-16): Angreifer sind in Reichweite, sobald sie ihre Reichweite
## vom RAND dieses Kreises entfernt stehen, statt sich unter ihm zu draengen. Der
## Gigant ebnet den Boden nur noch in diesem Kreis ein.
const GOLEM_TARGET_RADIUS_SHARE: float = 0.5
## Nahkampfgrenze an Golems nach Groesse (Nutzervorgabe 2026-11-18, ersetzt "keine Grenze"): der Umfang
## ihres Nahkampfrings (Radius Zielradius + Unit.MELEE_SLOT_RADIUS) abgerundet auf ganze Meter, geteilt
## durch GOLEM_MELEE_CALC_SPACING (nur zum Rechnen, keine eigene Abstandsmechanik — die Einheiten halten
## ohnehin UnitManager.SEPARATION_RADIUS), davon GOLEM_MELEE_SLOT_SHARE, abgerundet, hoechstens so viele
## Nahkaempfer gleichzeitig (mindestens die ueblichen 3). Frisch beschworen 8,2 m Ring: 8 / 0,5 = 16, 30 % = 4.
## So viele Plaetze liegen auch gleichmaessig rund um den Ring (Golem.melee_slot_count).
const GOLEM_MELEE_CALC_SPACING: float = 0.5
const GOLEM_MELEE_SLOT_SHARE: float = 0.3
## Mehrere Golems mit einem Bewegungsbefehl bekommen Zielpunkte, die um die Summe
## ihrer Koerperradien plus diesen Rand (m) auseinanderliegen (Bugfix 2026-11-16:
## die festen Packabstaende legten die Ziele ineinander).
const GOLEM_SLOT_MARGIN: float = 0.5
## WACHSTUM NACH STUFE 7 (Nutzervorgabe 2026-11-15, 2026-11-17 neu): der Gigant
## waechst weiter, ohne eine neue Stufe — alle GOLEM_GROWTH_KILLS (20) Kills ein
## Schritt, der Koerper je Schritt GOLEM_GROWTH_SIZE (8 %) groesser als davor
## (aufgezinst; bis 2026-11-17 alle 15 Kills 3 %).
## Flaechen (Handschlag-, Trommel- und Schneisenbreite) und Tempo wachsen viel
## langsamer als der Koerper, als POTENZ seines Wachstums seit Stufe 7:
##   Flaechen  x (Groesse / Stufe-7-Groesse) ^ GOLEM_GROWTH_AREA_EXPONENT (je 8 %
##             Koerper 1,96 %; das Verhaeltnis der frueheren 0,75 % je 3 %),
##   Tempo     x (Groesse / Stufe-7-Groesse) ^ GOLEM_GROWTH_SPEED_EXPONENT (je
##             Schritt 0,65 %; frueher 0,25 % je 3 %).
## Dieselben Potenzen gelten fuer Daemonen- und Genesisgolem ueber die ganze Groesse.
## Je Schritt +GOLEM_GROWTH_MAX_HP Lebensobergrenze, +GOLEM_GROWTH_REGEN Dauerheilung
## (seit 2026-11-18) und +1 Ziel; der Schaden steigt nicht mehr. Schluss ist bei GOLEM_MAX_HEIGHT (80 m, Nutzer
## 2026-11-17, vorher 100 m) nach 21 Schritten = 420 Kills ueber Stufe 7 (482
## insgesamt); dort gibt es die Haertung, +10 Leben/s, +120 LP und ein Ziel mehr (s. is_full_size).
## Nutzervorgabe 2026-11-18: ab Stufe 7 kostet jede Wachstumsstufe GOLEM_GROWTH_KILLS_RISE mehr Kills als
## die davor, abgerundet — ausgehend von den 20 Kills der Stufe 7 (GOLEM_GROWTH_KILLS): 21, 22, 23, 24, 25, 27 ...
## 73; Sitzgroesse 31,3 m nach 264 Kills, 80 m nach 912 (vorher je Stufe 20: 222 / 482; zuerst 16 %: 371 / 2836).
const GOLEM_GROWTH_KILLS: int = 20
const GOLEM_GROWTH_KILLS_RISE: float = 0.08
const GOLEM_GROWTH_SIZE: float = 0.08
const GOLEM_GROWTH_AREA_EXPONENT: float = 0.2527848   # = log(1,0075) / log(1,03)
const GOLEM_GROWTH_SPEED_EXPONENT: float = 0.0844716  # = log(1,0025) / log(1,03)
const GOLEM_MAX_HEIGHT: float = 80.0
## OVERDRIVE (Nutzervorgabe 2026-12-10; seit 2026-12-15 Gabe der Fuchsmagierin statt Schalter in den
## Optionen: gilt fuer die Golems ihres Stammes, Tribe.golem_overdrive): nur der NORMALE Golem. Ab GOLEM_OVERDRIVE_START_KILLS (2000) Kills waechst
## er wieder: alle GOLEM_OVERDRIVE_KILLS (250) weitere Kills ein Overdrive-Schritt, der Koerper je Schritt
## GOLEM_OVERDRIVE_GROWTH (8 %, aufgezinst ab 80 m) groesser, bis GOLEM_OVERDRIVE_MAX_HEIGHT (1 km: 33
## Schritte, 10250 Kills; seit 2026-12-15, vorher ab 3000 alle 150 = 7950). Je Schritt FLACH: +GOLEM_OVERDRIVE_DAMAGE Schaden fuer jeden Angriff ausser dem
## Trampeln (das waechst mit der Hoehe; Trommeln +1 fuer alle drei Schlaege zusammen), +GOLEM_OVERDRIVE_TARGETS
## Ziele, +GOLEM_OVERDRIVE_MAX_HP Lebensobergrenze, +GOLEM_OVERDRIVE_REGEN Leben/s. Was an der Groesse haengt
## (Reichweite, Flaechen, Tempo, Trampelschaden), waechst mit; Takt, Drehen und Hinsetzen bleiben auf dem
## Stand von 80 m (langsamer wird sie nicht). Ab GOLEM_OVERDRIVE_FRIENDLY_FIRE_HEIGHT trifft sie auch
## Eigenes (Einheiten, Fahrzeuge, Gebaeude; keine Golems), ohne dass es als Kill zaehlt. Bei 1 km zerbricht
## die Welt (WorldBreak) und die Partie endet unentschieden.
const GOLEM_OVERDRIVE_START_KILLS: int = 2000   # Nutzervorgabe 2026-12-15, vorher 3000
const GOLEM_OVERDRIVE_KILLS: int = 250          # Nutzervorgabe 2026-12-15, vorher 150
const GOLEM_OVERDRIVE_GROWTH: float = 0.08
const GOLEM_OVERDRIVE_MAX_HEIGHT: float = 1000.0
const GOLEM_OVERDRIVE_DAMAGE: int = 1
const GOLEM_OVERDRIVE_TARGETS: int = 2
const GOLEM_OVERDRIVE_MAX_HP: int = 100
const GOLEM_OVERDRIVE_REGEN: float = 6.0   # Nutzervorgabe 2026-12-15, vorher 10
const GOLEM_OVERDRIVE_FRIENDLY_FIRE_HEIGHT: float = 150.0
## Weltbruch: halbe Breite des Risses (m), Randzone bis zum unberuehrten Boden (m), Dauer des Absinkens (s),
## Wartezeit danach bis zum Endbildschirm (s) und laengste Wartezeit, bis die Figur ihre volle Groesse zeigt (s).
const WORLD_BREAK_HALF_WIDTH: float = 6.0
const WORLD_BREAK_FALLOFF: float = 8.0
const WORLD_BREAK_DURATION: float = 4.0
const WORLD_BREAK_END_DELAY: float = 2.0
const WORLD_BREAK_MAX_WAIT: float = 90.0
## Vor dem Riss explodiert die Golemin (Nutzervorgabe 2026-12-10, wie die Feuerramme, ohne Schaden): Zeit
## von der Explosion bis zum Riss (s), Kantenlaenge der Brocken im Netz des Modells (Einheiten des Netzes, die Figur ist dort ~1,4 hoch), hoechstens
## so viele Brocken, und um diesen Faktor langsamer als die Feuerramme (sonst fliegt alles in einer halben
## Sekunde; Wurfweite bleibt im Verhaeltnis zur Figur), Liegezeit der Brocken (s).
const WORLD_BREAK_EXPLODE_DELAY: float = 3.0
const GOLEM_OVERDRIVE_BURST_CELL: float = 0.2
const GOLEM_OVERDRIVE_BURST_PIECES: int = 200
const GOLEM_OVERDRIVE_BURST_SLOWDOWN: float = 3.0
const GOLEM_OVERDRIVE_BURST_REST: float = 6.0
const GOLEM_LEVEL_LIFETIME: float = 20.0
const GOLEM_LEVEL_REGEN: float = 3.0
const GOLEM_LEVEL_GROWTH: float = 0.2
const GOLEM_LEVEL_REACH_GROWTH: float = 0.1
## SCHADEN JE STUFE des normalen Golems nach Kategorie der Angriffe (Stufe 0-7; danach waechst der Schaden
## nicht mehr): flach auf den Grundschaden jedes Angriffs dieser Kategorie, im Stand wie im Sitzen
## (Nutzervorgabe 2026-11-19). Trommeln +8 = frueher +1 je Schlag und +5 fuer den ganzen Angriff; die
## drei Schlaege teilen sich den ganzen Schaden (Golem.drum_hit_damage).
const GOLEM_LEVEL_DAMAGE: Dictionary = {&"slam": 5, &"kick": 5, &"drum": 8, &"swat": 5, &"trample": 0}
## Der AUSGEWACHSENE normale Golem (80 m, mit der letzten Wachstumsstufe) bekommt noch einmal so viel Schaden
## je Kategorie dazu, im Stand wie im Sitzen (Nutzervorgabe 2026-11-19): Handschlag +5, Tritt +10, Trommeln +8.
const GOLEM_FULL_SIZE_DAMAGE: Dictionary = {&"slam": 5, &"kick": 10, &"drum": 8, &"swat": 0, &"trample": 0}
## AB STUFE 1 ignoriert der Golem die Kollision mit Einheiten (er laeuft durch sie
## hindurch, niemand wird von ihm weggeschoben) und TRAMPELT: jeder Feind unter
## seinem Koerper nimmt den Trampelschaden (aus der Groesse, s. u.), solange der Golem
## sich schneller als GOLEM_TRAMPLE_MIN_SPEED bewegt — im Stehen nie. Dasselbe
## Opfer hoechstens alle GOLEM_TRAMPLE_INTERVAL Sekunden.
## Nutzervorgabe 2026-12-12: ALLE Golemins marschieren ab ihrer ersten Stufe durch Einheiten hindurch
## und trampeln (Golem.tramples(), Golem.ignores_unit_collision()): der Golem ab Stufe
## GOLEM_TRAMPLE_STAGE, die Daemonengolemin ab der Wachstumsstufe GOLEM_TRAMPLE_STAGE (sie wird damit
## beschworen), die Genesisgolemin ab der Stufe GOLEM_TRAMPLE_STAGE. Vorher liefen Daemonengolemin
## (erst ab 30 m) und Genesisgolemin (erst ab Stufe 4) trotz Trampeln nicht durch Einheiten hindurch.
const GOLEM_TRAMPLE_STAGE: int = 1
## Trampelschaden seit 2026-11-15 (Nutzer) aus der GROESSE: Koerperhoehe in
## Metern / GOLEM_TRAMPLE_HEIGHT_PER_DAMAGE, gerundet, mindestens 1. Seit
## 2026-11-17 25 bei 80 m (vorher 20 bei 100 m; zwischendurch 40): Stufe 1 mit
## 5,7 m: 2; Stufe 6 mit 14,1 m: 4; Stufe 7 mit 16,9 m: 5. Kein Stufenbonus obendrauf.
## Nutzervorgabe 2026-11-23: 30 Schaden bei 80 m (vorher 3,2 m je Schaden, 25 bei 80 m).
const GOLEM_TRAMPLE_HEIGHT_PER_DAMAGE: float = 80.0 / 30.0
## Ueber GOLEM_TRAMPLE_SLOW_HEIGHT (200 m, nur im Overdrive) steigt der Trampelschaden langsamer: jeder
## weitere Meter zaehlt nur GOLEM_TRAMPLE_SLOW_SHARE (Nutzervorgabe 2026-12-15). 200 m: 75, 1 km: 225
## (vorher 375).
const GOLEM_TRAMPLE_SLOW_HEIGHT: float = 200.0
const GOLEM_TRAMPLE_SLOW_SHARE: float = 0.5
## Ein Golem, der mindestens so viel der Hoehe des Trampelnden hat, nimmt von dessen Trampeln keinen Schaden
## (Nutzervorgabe 2026-11-23: ab einem Viertel).
const GOLEM_TRAMPLE_IMMUNE_SHARE: float = 0.25
## Ab der hoechsten Stufe trampelt der Gigant auch GEBAEUDE nieder, solange er laeuft. Seit 2026-11-18
## (Nutzer) ueber Lebenspunkte wie jeder Golem-Angriff: jedes feindliche Gebaeude unter seinem Koerper nimmt
## alle GOLEM_TRAMPLE_BUILDING_INTERVAL Sekunden die Haelfte des Trampelschadens (GOLEM_BUILDING_DAMAGE_SHARE;
## Einheiten nehmen ihn ganz, im selben Takt) — 80 m: 12 LP/s. (Bis 2026-11-18 eine ganze Stufe alle 4 s.)
## Fahrzeuge behalten ihre 2 s (GOLEM_TRAMPLE_VEHICLE_INTERVAL).
const GOLEM_TRAMPLE_BUILDING_INTERVAL: float = 1.0
const GOLEM_TRAMPLE_VEHICLE_INTERVAL: float = 2.0
## GERADE WEGE ab der hoechsten Stufe (Nutzer 2026-11-15): der Gigant laeuft in
## geraden Linien — Gebaeude, Baeume und normales Gelaende (auch Haenge, die fuer
## alle anderen zu steil sind) halten ihn nicht mehr auf, kein Zickzack ums
## Hindernis. Was bleibt: das Meer, der Kartenrand und GROSSE Klippen — eine Stufe
## von mehr als GOLEM_GIANT_STEP_SHARE seiner Koerperhoehe auf einem Meter Weg
## (Stufe 7 mit 16,9 m: 2,5 m, 80 m: 12 m; zum Vergleich: fuer Fusseinheiten ist bei 1,5 m
## Schluss). Ist die Luftlinie versperrt, wird der normale Weg gesucht und
## danach begradigt. 0,2 -> 0,15 (Nutzervorgabe 2026-12-07).
const GOLEM_GIANT_STEP_SHARE: float = 0.15
## GOLEMS UNTEREINANDER (Nutzer 2026-11-16): sie koennen nicht ineinander stehen.
## Zwei Golems — egal welcher Stufe und welchen Stamms — halten mindestens die
## Summe ihrer Koerperradien mal GOLEM_BODY_GAP Abstand; ueberlappen sie, schieben
## sie sich auseinander (der kleinere weicht staerker aus). Die Kollision mit
## normalen Einheiten bleibt ab Stufe 1 ausgeschaltet.
## 1,0 -> 0,9 (Nutzervorgabe 2026-11-18: der Kollisionsradius der Golems untereinander 10 % kleiner).
const GOLEM_BODY_GAP: float = 0.9
## KLEINE GOLEMS AN GROSSEN (Nutzervorgabe 2026-11-18): reicht der kleinere hoechstens bis
## GOLEM_KNEE_HEIGHT_SHARE der Hoehe des groesseren (bis zu dessen Knien), zaehlt vom grossen nur der
## Beinbereich: GOLEM_LEG_RADIUS_SHARE seines Koerperradius. Die Regel gilt je Paar (symmetrisch) fuer den
## Abstand, die Zielplaetze und das Ausweichen. Beide Werte sind Schaetzwerte der Proportionen.
const GOLEM_KNEE_HEIGHT_SHARE: float = 0.28
const GOLEM_LEG_RADIUS_SHARE: float = 0.6
## WASSER AB 30 m (Nutzervorgabe 2026-11-18, alle Golems): ab dieser Koerperhoehe ertrinken sie nicht
## mehr und laufen ueber Wasser — auf dem Meeresboden (Insel bis 2 m, Seen bis 8 m tief; die Klippenregel
## des geraden Wegs gilt dort wie an Land). Gerade Linien ueber Wasser nimmt jeder Golem ab dieser Hoehe;
## die normale Wegsuche kennt weiter nur Land (ein Umweg ueber Wasser wird nicht gesucht).
const GOLEM_WATER_WALK_HEIGHT: float = 30.0
## BEWEGUNGSFREIHEIT (Nutzer 2026-11-17): ist der Zielort eines Bewegungsbefehls von
## anderen Golems belegt (ihr Koerper passte dort nicht hin), gilt sie als
## angekommen, sobald sie bis auf GOLEM_BLOCKED_ARRIVE_BODIES eigene Koerperradien an
## die Stelle heran ist, an der sie den Blockierer beruehrt — statt ihn wegzuschieben.
const GOLEM_BLOCKED_ARRIVE_BODIES: float = 2.0
## Beruehrung zweier Golems: Abstand hoechstens Summe der Koerperradien plus dieser
## Anteil des eigenen Radius (mindestens GOLEM_CONTACT_MIN Meter).
const GOLEM_CONTACT_SHARE: float = 0.25
const GOLEM_CONTACT_MIN: float = 0.3
## AUSWEICHEN (Nutzer 2026-11-17): ein untaetiger grosser Koerper (Golem, Katapult,
## Feuerramme, Luftschiff — Luftschiffe nur unter sich), der einem laufenden im Weg
## steht, tritt zur Seite (quer zu dessen Laufrichtung), sobald der bis auf
## BODY_YIELD_LOOKAHEAD seiner eigenen Koerperradien heran ist — mit
## BODY_YIELD_SPEED_SHARE seines Tempos. Nicht, wenn der Laufende genau dorthin
## will, wo er steht. Ein Fahrzeug braucht dafuer Fahrbesatzung.
const BODY_YIELD_LOOKAHEAD: float = 3.0
const BODY_YIELD_SPEED_SHARE: float = 0.6
## Wie GOLEM_BLOCKED_ARRIVE_BODIES fuer Fahrzeuge: angekommen, sobald es bis auf
## diesen Anteil seines eigenen Abstandsradius an die Beruehrungsstelle heran ist.
const VEHICLE_BLOCKED_ARRIVE_SHARE: float = 1.0
## ANLAUF IN SCHLAGDISTANZ (Nutzer 2026-11-17): muss sie zum Ziel hinlaufen (oder
## kommt sie aus der Bewegung), laeuft sie naeher heran als ihre Reichweite: bis das
## Ziel im Kreis des Handschlags liegt — Aufschlagpunkt der Haende plus dieser Anteil
## des Handschlag-Radius. Aus dem Stand greift sie weiter auf volle Reichweite an;
## steht ein anderer Golem im Weg, reicht ebenfalls die volle Reichweite.
const GOLEM_CLOSE_IN_SLAM_SHARE: float = 0.5
## REICHWEITE WAECHST MIT DEM KOERPER (Nutzer 2026-11-16): Arme und Beine werden
## mit dem Koerper laenger — bis dahin wuchs die Reichweite nur 10 % je Stufe
## (wie die Wirkflaechen) und der grosse Golem musste fast auf sein Ziel treten.
## Jetzt waechst alles, was an der GLIEDERLAENGE haengt, mit dem "Gliederfaktor"
## = Groessenfaktor hoch e, wobei e so gewaehlt ist, dass bei 100 m genau
## GOLEM_LIMB_SHARE_AT_MAX (60 %) des rein koerperproportionalen Werts
## herauskommt (e = 0,833; sanfter als 1:1, Nutzervorgabe):
##   Reichweite (Stufe 6: 7,5 m, Stufe 7: 10,5 m, 100 m: 38 m),
##   Laenge der Tritt-Schneise nach vorn und hinten,
##   Abstand des Handschlag-Aufschlagpunkts vom Koerper.
## Die GROESSE der Flaechen (Radius des Handschlags, Breite der Schneise) bleibt
## beim langsamen Wachstum von 10 % je Stufe (GOLEM_LEVEL_REACH_GROWTH).
const GOLEM_LIMB_SHARE_AT_MAX: float = 0.6
## Hoehe, an der GOLEM_LIMB_SHARE_AT_MAX und GOLEM_KICK_LENGTH_SHARE_AT_MAX gelten
## (Nutzer 2026-11-17): die alten 100 m, auch nachdem der Golem bei 80 m aufhoert
## zu wachsen — so bleiben Reichweite und Schneise der Stufen 1-6 unveraendert
## (80 m: 34,5 m Reichweite).
const GOLEM_LIMB_ANCHOR_HEIGHT: float = 100.0
## ... und der ZUWACHS daraus faellt ueber alle Stufen noch einmal 10 % staerker
## aus (Nutzer 2026-11-16): Gliederfaktor = 1 + (Groesse^e - 1) x
## GOLEM_LIMB_GROWTH_BONUS. Stufe 0 bleibt bei 3,0 m; Stufe 6: 7,9 m, Stufe 7:
## 11,2 m, 100 m: 41,6 m (statt 7,5 / 10,5 / 38,1).
const GOLEM_LIMB_GROWTH_BONUS: float = 1.1
## LAENGE DER TRITT-SCHNEISE (Nutzer 2026-11-16): sie waechst langsamer als die
## Glieder — bei 100 m ist sie GOLEM_KICK_LENGTH_SHARE_AT_MAX der Laenge, die der
## Gliederfaktor allein ergaebe (90 %: 53,0 statt 58,9 m vor, 37,2 statt 41,3 m
## zurueck). Auf Stufe 0 unveraendert; dazwischen ist der Zuwachs ueber 1 um
## denselben Anteil gekuerzt (Golem.kick_limb_factor). Die Reichweite bleibt.
const GOLEM_KICK_LENGTH_SHARE_AT_MAX: float = 0.9
## RADIUS VON HANDSCHLAG UND TROMMELN am Wachstumsende (Nutzer 2026-11-16: "kann
## auch besser skalieren, am Ende koennen da 12 m sein"). Bis Stufe 7 bleibt es
## beim langsamen Flaechenwachstum (Stufe 7: 5,8 m); in den Wachstumsschritten
## danach waechst der Radius gleichmaessig bis auf diesen Wert bei 100 m (1,4 %
## je Schritt statt 0,75 % — vorher endete er bei 8,6 m). Die Breite der
## Tritt-Schneise bleibt bei 0,75 % je Schritt.
const GOLEM_SLAM_RADIUS_AT_MAX: float = 12.0
## FLAECHEN UND REICHWEITEN WACHSEN AB 30 m GENAU MIT DEM KOERPER (Nutzervorgabe 2026-11-18,
## alle drei Golems): ab GOLEM_BODY_SCALE_HEIGHT nehmen reach_factor (Breite der Tritt-Schneise),
## slam_scale (Handschlag- und Trommel-Radius), limb_factor (Reichweite, Aufschlagpunkt der Haende)
## und kick_limb_factor (Laenge der Tritt-Schneise) die Werte des normalen Golems in seiner ersten
## Sitzgroesse (31,3 m, GOLEM_BODY_*_AT_ANCHOR), mal Koerperbreite / GOLEM_BODY_ANCHOR_WIDTH
## (Breite = Modellmassstab x Groesse). Darunter alles wie bisher. Gleiche Koerperanteile fuer alle
## drei Golems (Nutzerentscheidung): der Daemonengolem ist 25 % breiter, seine Flaechen also auch;
## Daemon und Genesis springen an der Schwelle etwas nach oben. Normaler Golem bei 80 m: Reichweite
## 40 statt 34,5 m, Handschlag-Radius 18 statt 12 m, Schneise 10,5 statt 5,2 m breit.
const GOLEM_BODY_SCALE_HEIGHT: float = 30.0
##   Seit 2026-12-07 (Nutzervorgabe: "body_scale bei allen auf 1 setzen. werte fuer golem anpassen, sodass es etwa
##   gleich bleibt wie jetzt") ist die Breite die des MODELLS (Golem.body_width_scale = model_scale, gleichmaessig
##   MODEL_SCALE_Y), nicht mehr die der gestauchten Statur (MODEL_SCALE, 11 % breiter), und der Daemonengolem hat keinen
##   eigenen Breitenfaktor mehr. Damit die Golemin genau gleich bleibt, ist die Bezugsbreite im selben Verhaeltnis
##   kleiner: 8,704786 x 4,725 / 5,25 = 7,834307 (ihre Breite bei 31,3 m). Genesis- und Daemonengolem werden danach
##   eigens gebalanct.
const GOLEM_BODY_ANCHOR_WIDTH: float = 7.8343074
const GOLEM_BODY_REACH_FACTOR_AT_ANCHOR: float = 2.276884
const GOLEM_BODY_SLAM_SCALE_AT_ANCHOR: float = 2.706449
const GOLEM_BODY_LIMB_FACTOR_AT_ANCHOR: float = 5.215458
const GOLEM_BODY_KICK_LIMB_AT_ANCHOR: float = 4.761154
## Ab GOLEM_BODY_SCALE_HEIGHT folgt die Tritt-Schneise der ANIMATION (Nutzervorgabe 2026-11-22: "wir balancen
## nur die Werte nach 30 m, wenn das Wachstum genau skaliert; dort so anpassen, dass es zur Animation passt (vorne
## laenger, hinten kuerzer)" — ersetzt "vorne 5 % kuerzen" vom 2026-11-18). Darunter bleibt alles, wie es war.
## Vorn reicht sie bis zur Fussspitze beim Treffer, hinten so weit, wie das Bein ausholt. Gemessen am Clip kick
## (golem_bewegung_niedlich_ausholen.mjs, 2026-11-22) im 4-m-Modell, je der groesste Wert der drei Golems
## (Spitze: normaler Golem 2,291 / Genesis 2,275 / Daemon 2,266 m; Bein: Daemon 1,563 / normal 1,553 / Genesis 1,552 m).
## Aendert sich der Clip, die beiden Masse nachmessen. Das Modell waechst ab 30 m wie body_anchor_ratio
## (Modellbreite = Modelltiefe), daraus die Anteile an der bisherigen Laenge: vorn 0,986 (31,3 m: 19,9 statt
## 19,2 m), hinten 0,961 (31,3 m: 13,6 statt 14,2 m).
## Die Masse des alten Modells (Spitze 2,2914, Bein 1,5630) und die Anteile daraus (GOLEM_BODY_KICK_FRONT/BACK_SHARE)
## sind seit 2026-12-07 entfernt: alle drei Golems haben das neue Modell und nehmen GOLEM_FINE_KICK_ANIM_* unten.
## MASSE DES UEBERARBEITETEN GOLEMS (Nutzervorgabe 2026-12-06: "zonen fuer den golem anpassen auf die jetzige
## statur"; Modell "Golem fein" aus der Werkstatt, seit 2026-12-06 im Spiel und nicht mehr gestaucht). Die
## gemeinsamen Masse oben (GOLEM_SIT_*, GOLEM_CRAB_AIR_BACK, GOLEM_KICK_ANIM_*) sind am alten Modell gemessen und
## gelten weiter fuer Daemonen- und Genesisgolem; der Golem nimmt diese hier (Golem.sit_kick_from usw., die beiden
## Unterklassen ueberschreiben sie mit den gemeinsamen). Meter des 4-m-Modells, gemessen an den Clips gegen
## feet_point; Lagen skalieren wie das Modell (model_scale), die GROESSE der Flaechen bleibt unveraendert.
##   Bein strecken im Sitzen: das Hueftgelenk liegt 1,13 hinter feet_point (altes Modell 1,25), die gestreckte
##   Schuhspitze bei 1,26 (alt 1,03); die Schneise endet wie bisher 0,14 hinter der Spitze. Bei 31,3 m: von 8,9 m
##   hinter bis 11,0 m vor den Fuessen (vorher 9,8 / 9,2 m — sie endete 0,7 m vor der Schuhspitze).
##   NEUE SITZHALTUNG (2026-12-07, Werkstatt: "die beinhaltung finde ich grundsaetzlich beim genesisgolem etwas
##   besser"; das Becken kippt im Sitz mit, die Fuesse stehen weiter vor): der Koerper liegt 0,27-0,29 weiter hinter
##   den Fuessen, Haende, Ruecken und Kopf gegen das Becken wie vorher. Neu gemessen (vorher in Klammern): Hueftgelenk
##   1,42 (1,13) hinter feet_point, gestreckte Schuhspitze 0,97 (1,26) davor; die Schneise ist gleich lang und endet
##   wie bisher 0,14 hinter der Spitze. Bei 31,3 m: von 11,1 m hinter bis 8,7 m vor den Fuessen (vorher 8,9 / 11,0).
##   Dieselben Masse gelten seit 2026-12-07 fuer den Genesisgolem (neues Modell aus der Werkstatt, misst 1-2 cm
##   anders: Huefte 1,44, Spitze 0,99, Haende 2,52, Figur 2,67, Kopf 3,06, Tritt 2,415 / 1,607) und fuer den
##   Daemonengolem (ebenso, Schnuerkleid: Huefte 1,405, Spitze 1,03 - der Jeansschuh ist laenger -, Haende 2,47,
##   Figur 2,62, Kopf 3,03, Tritt 2,400 / 1,614). Die gemeinsamen Masse oben nimmt seitdem keiner mehr.
const GOLEM_FINE_SIT_KICK_FROM: float = 1.42
const GOLEM_FINE_SIT_KICK_TO: float = 1.11
##   DAEMONENGOLEM, TRITTLAENGEN (Nutzervorgabe 2026-12-07: "trittlaengen im sitzen (und ggf. stehen) beim
##   daemonengolem anpassen"): seine Tritt-Schneisen enden an SEINEM Modell (Mass oben, zonen_messen.mjs). Im Sitzen
##   vom Hueftgelenk 1,405 hinter feet_point bis 0,14 hinter der gestreckten Spitze des Jeansschuhs (1,027 + 0,14):
##   bei 31,3 m 11,0 m hinter bis 9,1 m vor den Fuessen (mit den Massen der Golemin 11,1 / 8,7). Im Stand Spitze
##   2,400 vor, Bein 1,614 hinter dem Ursprung (Golemin 2,391 / 1,582): +0,4 % vorn, +2 % hinten.
const DEMON_GOLEM_SIT_KICK_FROM: float = 1.405
const DEMON_GOLEM_SIT_KICK_TO: float = 1.167
const DEMON_GOLEM_KICK_ANIM_TOE: float = 2.400
const DEMON_GOLEM_KICK_ANIM_BACK: float = 1.614
##   GENESISGOLEM, ebenso (Nutzervorgabe 2026-12-07: "jetzt den genesisgolem balancen", wie beim Daemon): im Sitzen von
##   der Huefte 1,44 hinter feet_point bis 0,14 hinter der Schuhspitze (0,993 + 0,14; bei 31,3 m 11,3 m hinter bis 8,9 m
##   vor den Fuessen statt 11,1 / 8,7), im Stand Spitze 2,415 vor, Bein 1,607 hinter dem Ursprung (+1 % / +1,6 %).
const GENESIS_GOLEM_SIT_KICK_FROM: float = 1.44
const GENESIS_GOLEM_SIT_KICK_TO: float = 1.133
const GENESIS_GOLEM_KICK_ANIM_TOE: float = 2.415
const GENESIS_GOLEM_KICK_ANIM_BACK: float = 1.607
##   Haende im Sitzen (Mitte der Sohle 2,50 hinter feet_point; 2026-12-06 2,24, altes Modell 2,15) — Bodenhoehe unter
##   den Haenden, Mitten des Handstampfers; Einebnen hinten bis knapp hinter den Ruecken (Figur reicht bis 2,66;
##   2026-12-06 2,39, alt 2,30).
const GOLEM_FINE_SIT_HAND_BACK: float = 2.5
const GOLEM_FINE_SIT_LEVEL_BACK: float = 2.72
##   Kopfstoss im Krebsstand: die Spitze des Kopf-Schuhs liegt 1,77 hinter der Sitzmitte (2026-12-06 1,50, alt 1,43);
##   die Zone beginnt wieder knapp an ihr (2,4 + 0,27).
const GOLEM_FINE_CRAB_AIR_BACK: float = 2.67
##   Tritt im Stand ab GOLEM_BODY_SCALE_HEIGHT: Spitze des tretenden Schuhs beim Treffer 2,391 vor, Bein beim Ausholen
##   1,582 hinter dem Ursprung (alt 2,291 / 1,553). Die Schneise reicht so weit, wie das MODELL dort reicht
##   (model_scale, nicht die Breite der alten Statur): bei 31,3 m 18,7 m vor und 12,4 m hinter ihr (vorher 19,9 / 13,6).
const GOLEM_FINE_KICK_ANIM_TOE: float = 2.391
const GOLEM_FINE_KICK_ANIM_BACK: float = 1.582
##   GRUNDFLAECHE (Nutzervorgabe 2026-12-06: "der trefferkreis sollte nicht zu gross bleiben, wenn ihre statur sich
##   geaendert hat"; "ja, beide 0,95"): in der Draufsicht ist das neue Modell bei 31,3 m nur ~5 % schmaler als die
##   gestauchte alte Statur (Flaeche stehend 37,7 -> 33,7 m2, sitzend 87,5 -> 78,2 m2, -11 %; Radius gleicher Flaeche
##   -5 / -5,5 %; Rumpfbreite -5 / -9 %) - der Modellmassstab ist 10 % schmaler, der Koerper aber voller gebaut.
##   Mit diesem Faktor schrumpfen ihr Trefferkreis (Golem.target_radius, stehend und sitzend) und die Groesse ihrer
##   Sitzflaechen (Golem.sit_body_ratio); Daemonen- und Genesisgolem: 1 (Golem.body_footprint_scale; der Genesisgolem
##   auch mit dem neuen Modell seit 2026-12-07 - ob er ebenfalls 0,95 bekommt, ist eine Balance-Frage, offen).
##   Vorher folgten die Lagen der Sitzzonen schon dem schmaleren Modell, die Flaechen nicht - sie traf sitzend weit
##   mehr (diag_golem_sit_waves, 8 Seeds: +13 % Kills ohne Wachstum, +52 % mit). Mit 0,95 fuer beides etwa wie vor dem
##   Modellwechsel (Ueberlebenszeit 159 statt 174 s ohne, 163 statt 165 s mit Wachstum).
const GOLEM_FINE_BODY_SCALE: float = 0.95
## EINZELNE SITZFLAECHEN DER GOLEMIN (Nutzervorgabe 2026-12-06, nach der Draufsicht bei 31,3 m): Faktor auf die
## Flaeche bzw. Reichweite einzelner Sitzangriffe, der normalen Golemin und seit 2026-12-07 auch des Daemonengolems
## (Nutzervorgabe: "Die faktoren mit dem wischer, handstampfer hinten und handseitenstampfer sollen auch auf den
## daemonengolem angewendet werden"; Golem.sit_area_factor, geerbt) und des Genesisgolems (ebenso, "jetzt den
## genesisgolem balancen"). Handstampfer hinten (sit_clap) 10 % kleiner, Arm-Wischer (sit_wipe) 10 % weniger Reichweite,
## Handschlag seitlich neben Huefte und Knie (sit_hand_slam) 10 % groesser. Fehlende Zeilen: 1.
const GOLEM_FINE_SIT_AREA: Dictionary = {&"sit_clap": 0.9, &"sit_wipe": 0.9, &"sit_hand_slam": 1.1}
## EIGENE SCHNEISE JE BEIN (Nutzervorgabe 2026-11-18, wie im Sitzen): die Schneise des Tritts liegt
## um den Abstand des Beins zur Seite versetzt — rechtes Bein (Clip kick) rechts, linkes (kick_l) links.
## Der Abstand waechst mit dem Koerper und ist so gewaehlt, dass die beiden Schneisen sich ab
## GOLEM_BODY_SCALE_HEIGHT in der Mitte genau beruehren (halbe Schneisenbreite bei 31,3 m); darunter ist
## die Schneise des normalen Golems im Verhaeltnis breiter und sie ueberlappen (gewollt). Der Abstand ist
## nie groesser als die halbe Schneisenbreite (Bugfix 2026-11-22: Daemon- und Genesisgolem hatten
## zwischen ~17 und 30 m eine Luecke in der Mitte, ein Ziel genau vor ihnen wurde nie getroffen;
## Golem.kick_leg_offset). Getreten wird mit dem Bein, das
## mehr trifft; bei Gleichstand das auf der Seite des Ziels, sonst abwechselnd. Ein Ziel genau vor ihr
## liegt in beiden Schneisen (GOLEM_KICK_LANE_SLACK).
const GOLEM_KICK_LANE_SLACK: float = 0.001
## ANGRIFFSTAKT NACH GROESSE (Nutzer 2026-11-15, ersetzt "der Takt bleibt 1,8 s"):
## die Abklingzeit waechst langsam mit dem Koerper — linear in der Koerperhoehe
## von GOLEM_STRIKE_COOLDOWN (1,8 s, Startgroesse) bis GOLEM_STRIKE_COOLDOWN_MAX
## bei 100 m (Stufe 7 mit 21 m: 2,18 s). Die Angriffsanimationen werden
## entsprechend langsamer und fuellen die Abklingzeit weiter aus.
## Nutzer 2026-11-17: 3 s bei 80 m (vorher 4 s bei 100 m; bei 80 m waren es 3,54 s).
const GOLEM_STRIKE_COOLDOWN_MAX: float = 3.0
## TEMPODECKEL (Nutzer 2026-12-21): alle Zeiten, die mit der Groesse langsamer werden (Angriffstakt und
## damit Ausholen/Animationen, Haltungswechsel, Hinsetzen, Krebsgang, Drehen), werden in der Hoehe
## bis GOLEM_TEMPO_MAX_HEIGHT gerechnet und bleiben darueber stehen (Golem.tempo_height); vorher galt der
## Deckel bei 80 m und nur im Overdrive, Daemonen- und Genesisgolemin rechneten ungedeckelt weiter.
## Unter 80 m aendert sich nichts; der Takt laeuft linear weiter bis 3,64 s bei 120 m. Die
## Prozentboni (Daemonengolemin -15 %, Engelsgolemin -20 %) gelten damit in jeder Groesse.
## Das Gehen bleibt wie bisher (Golem.speed_for_size).
const GOLEM_TEMPO_MAX_HEIGHT: float = 120.0
## DREHRATE (Nutzer 2026-11-15): der Golem dreht sich nicht mehr augenblicklich.
## Sein Koerper folgt der Blickrichtung mit GOLEM_TURN_RATE_FULL_SHARE der Feuerrammen-Drehrate
## bei 80 m (GOLEM_MAX_HEIGHT), darunter und darueber mit der Wurzel der Groesse (Nutzervorgabe
## 2026-11-19, Golem.standing_turn_rate: Rate x Wurzel(80 m / Hoehe), unter GOLEM_HEIGHT wie dort —
## frisch 300, Stufe 7 159, 31,3 m 117, 50 m 92, 80 m 73 Grad/s; vorher linear von GOLEM_TURN_RATE
## 8 rad/s = 458 Grad/s bei Startgroesse, bei 31,3 m noch 322 Grad/s). Bis 2026-11-17 galt der Wert bei 100 m. Seit 2026-11-16 (Nutzer) dauert die Drehung
## dort 10 % laenger: 0,7 / 1,1 = 63,6 % (1,27 rad/s: eine halbe Drehung in 2,5 s
## statt 2,2 s); dazwischen faellt die Rate weiter linear. Angegriffen wird erst, wenn er bis auf GOLEM_ATTACK_ALIGN_DEG auf
## das Ziel gedreht ist; solange er sich dreht, laeuft er langsamer (mindestens
## GOLEM_TURN_MIN_SPEED_SHARE seines Tempos), damit er nicht seitwaerts gleitet.
## Nutzervorgabe 2026-11-19: die Drehung im Stand wieder 10 % schneller (0,7 / 1,1 x 1,1 = 0,7; 80 m 80 Grad/s,
## 31,3 m 128, frisch 330 Grad/s).
const GOLEM_TURN_RATE_FULL_SHARE: float = 0.7
const GOLEM_ATTACK_ALIGN_DEG: float = 25.0
const GOLEM_TURN_MIN_SPEED_SHARE: float = 0.2
## TROMMELN (Nutzer 2026-11-15): eine Variante des Handschlags — drei Schlaege
## auf den Boden, linke Hand, rechte Hand, linke Hand (Clip "drum_low", Aufschlaege
## Golem.DRUM_HITS im Clip; aus dem Stand kommt das Buecken davor).
## Flaeche wie der Handschlag. Werte seit 2026-11-16 (Nutzer; vorher 40 Schaden
## gesamt, 1,4-fache Abklingzeit des Handschlags):
##   die drei Schlaege teilen sich den Schaden des Angriffs (Grundwert 42, je Stufe +8,
##   GOLEM_LEVEL_DAMAGE drum — Stufe 6: 3 x 30 = 90; der letzte Schlag nimmt den Rest);
##   die Abklingzeit ist der normale Angriffstakt (1,8 s bei Startgroesse), nicht
##   der verkuerzte der gebueckten Haltung.
## Gewaehlt wird es, wenn es mehr Schaden je Sekunde bringt als Handschlag und
## Tritt (s. GOLEM_STRUCTURE_VALUE). Hochwirbeln/Rollen, Gebaeudestufe und
## Fahrzeugtreffer gibt es nur beim LETZTEN der drei Schlaege.
## RADIUS DES TROMMELNS (Nutzer 2026-11-16): 10 % groesser als der Kreis des
## Handschlags, auf allen Stufen (Golem.ground_radius) — Mittelpunkt wie dort.
## Die Aufschlaege im Clip stehen in Golem.DRUM_HITS (Modelldaten).
## SPRUNG (stomp, Nutzer 2026-11-16): sie springt auf der Stelle und landet auf
## beiden Fuessen — Schaden RUNDHERUM UM SIE SELBST. Nur aus dem Stand.
##   Flaeche:  Kreis um ihre Mitte, der Trampelradius (Koerper) mal 5/3 (zwei
##             Drittel groesser: Stufe 0 1,29 m, Stufe 6 3,87 m, Stufe 7 5,80 m)
##   Schaden:  2 x der Trampelschaden (aus der Groesse, kein Stufenbonus: Stufe 0-2
##             2, Stufe 3-5 4, Stufe 6 6, Stufe 7 8, 80 m 50) — bei der LANDUNG
##   Ziele:    doppelt so viele wie die Grundzahl, also wie das Trampeln
##             (2026-11-16; vorher die Haelfte mehr)
##   Gebaeude: jedes in der Flaeche verliert GOLEM_STOMP_BUILDING_STAGES Stufen
##             (wie bei den anderen Angriffen; 0 = der Sprung laesst Gebaeude
##             stehen), der Gigant trifft auch Fahrzeuge. Niemand wird geworfen.
## NACH DER LANDUNG IST SIE GEBUECKT (der Clip "stomp" endet in der gebueckten
## Ruhe). Das Abfangen gehoert zum Angriff, der Schaden ist da schon gefallen.
## Danach bleibt sie unten, wenn sie von dort weiterschlagen will — oder sie
## richtet sich sofort wieder auf; das kostet die normale Zeit eines
## Haltungswechsels (Clip "crouch_up") und gehoert ebenfalls noch zum Angriff
## (die Mindestzeit der Haltung gilt dafuer nicht).
## Abklingzeit bei Startgroesse: genau die Laenge des Clips — wer unten bleibt, schlaegt
## gleich nach dem Abfangen weiter (2026-11-16, Nutzer: 0,2 s schneller — vorher Landung
## 0,8 s, Abklingzeit 1,2 s).
const GOLEM_STOMP_BUILDING_STAGES: int = 1
## LUFTSCHLAG NACH HOEHE (Nutzer 2026-11-15): Luftschiffe fliegen auf 10 m, schon
## der Stufe-6-Golem ist 14 m gross — ein Schlag nach OBEN passt dann nicht mehr.
## Die Animation richtet sich nach der Hoehe des Schiffs ueber seinen Fuessen,
## gemessen an seiner Koerperhoehe: darueber als GOLEM_AIR_HIGH_SHARE der Schlag
## nach oben ("swat"), darunter als GOLEM_AIR_LOW_SHARE ein Tritt, dazwischen ein
## waagerechter Schwinger ("swipe"). Wirkung und Reichweite sind dieselben.
const GOLEM_AIR_HIGH_SHARE: float = 0.8
const GOLEM_AIR_LOW_SHARE: float = 0.4
## AGGRO (Nutzer 2026-11-15: "am Ende greift der kaum noch was von sich aus an"):
## der Radius, in dem er von sich aus angreift, waechst mit dem KOERPER —
## MELEE_AGGRO_RADIUS (8 m) x Groessenfaktor, also immer rund 1,7 Koerperhoehen
## (Stufe 6: 23,9 m, Stufe 7: 35,8 m). Gedeckelt bei GOLEM_AGGRO_MAX, sonst
## reichte der Radius des 100-m-Giganten (169 m) ueber die ganze Karte.
const GOLEM_AGGRO_MAX: float = 60.0
## Der Aggro-Radius deckt immer mindestens diesen Anteil der eigenen Angriffsreichweite (Golem.reach) ab,
## auch ueber GOLEM_AGGRO_MAX hinaus (Nutzervorgabe 2026-12-15: im Overdrive reichte sie bis 500 m, sah
## aber nur 60 m weit). Bis 80 m bleibt es bei GOLEM_AGGRO_MAX (Reichweite dort 40 m).
const GOLEM_AGGRO_MIN_REACH_SHARE: float = 0.75
## ZIELPRIORITAET (Nutzer 2026-12-06): ein Gegner, der die Golemin gerade
## aktiv angreift (Ziel ist sie, er kaempft, nicht in der zweiten Reihe), bekommt
## GOLEM_ATTACKER_WEIGHT-mal so viel Aufmerksamkeit wie einer, der das nicht tut:
## sein Schaden zaehlt in der Angriffswahl so viel mehr, seine Entfernung bei der
## Zielwahl und in der Reihenfolge des Zieldeckels so viel weniger. Gilt fuer
## alle drei Golems, stehend und sitzend; befohlene Ziele bleiben unberuehrt.
const GOLEM_ATTACKER_WEIGHT: float = 2.0
## Die gegnerische Schamanin ist immer das Topziel (Nutzer 2026-12-06): dieselbe
## Gewichtung mit einem Faktor, gegen den nichts anderes ankommt — jeder Angriff,
## der sie trifft, schlaegt jeden, der sie verfehlt; steht sie im Aggro-Radius,
## wird sie zum Ziel, auch mitten in einem selbst gewaehlten Kampf.
const GOLEM_SHAMAN_WEIGHT: float = 1000000.0
## So oft (Sekunden) prueft sie im selbst gewaehlten Kampf, ob die Schamanin oder
## ein Angreifer mehr Aufmerksamkeit verdient als ihr Ziel.
const GOLEM_PRIORITY_RECHECK: float = 0.5
## FAHRZEUGE ab der hoechsten Stufe (Nutzer 2026-11-15): Tritt, Handschlag und
## Trampeln treffen auch Bodenfahrzeuge, die nicht unter der eigenen Flagge
## stehen (feindliche, bemannt oder verlassen). Es gelten die Schadensstufen
## des Fahrzeugs (CrewedVehicle.take_crush_hit): Katapult sofort zerstoert,
## Feuerramme verliert eines ihrer 3 Leben. Getrampelt wird je Fahrzeug
## hoechstens alle GOLEM_TRAMPLE_VEHICLE_INTERVAL (2 s; Gebaeude seit 2026-11-16
## nur noch alle 4 s).
const GOLEM_TRAMPLE_INTERVAL: float = 1.0
const GOLEM_TRAMPLE_MIN_SPEED: float = 0.5
## AUF DER HOECHSTEN STUFE schlaegt der Golem auch nach LUFTSCHIFFEN (Nutzervorgabe
## 2026-11-15): steht ein bemanntes feindliches Luftschiff in seiner Reichweite
## (flach gemessen, dieselbe wie am Boden), holt er mit einem eigenen Schlag nach
## oben aus (Clip `swat`, Werte in der Angriffstabelle). Jeder Treffer ist EIN
## Huellentreffer wie beim Katapult — AIRSHIP_HULL_HITS (2) zerstoeren das Schiff.
## ...und er VERFOLGT sie: steht er sonst untaetig herum, laeuft er einem bemannten
## feindlichen Luftschiff im Umkreis GOLEM_AIR_CHASE_RADIUS nach — aber nur, wenn
## er eine Stelle in Schlagweite des Schiffs zu Fuss erreichen kann (gleiche
## Insel; ein Schiff ueber offenem Wasser laesst er ziehen).
const GOLEM_AIR_CHASE_RADIUS: float = 25.0
## Keinen Vorrang hat das Luftschiff (Nutzervorgabe 2026-12-10: sie ging Zeppeline an und lief zu ihnen, waehrend
## viel mehr Leute um sie herum standen, und wurde dabei gegrillt): in der Abwaegung zaehlt es als
## GOLEM_AIRSHIP_UNIT_COUNT Einheiten (sechs an Bord und das Schiff). Sie schlaegt danach nur, wenn ihr bester
## Bodenangriff weniger trifft (jede Einheit mit ihrer Aufmerksamkeit foe_weight, ein Gebaeude
## GOLEM_BUILDING_VALUE_SHARE, ein Fahrzeug 1), und verfolgt es nur, wenn weniger Gegner in ihrem Aggroradius
## stehen. Ein befohlenes Schiff geht weiter vor.
const GOLEM_AIRSHIP_UNIT_COUNT: int = 7
## KONTER gegen den Golem (Nutzervorgabe 2026-11-15):
##  * FEUER macht wieder vollen Schaden (15/s wie bei jeder Einheit) — weiterhin
##    ohne Panik. Das Rinnsal GOLEM_BURN_DPS gilt nur noch fuer den
##    AUSGEWACHSENEN Golem (100 m): der ist feuerresistent.
##  * BLITZ macht GOLEM_LIGHTNING_MULT-fachen Schaden (480 statt 240) — beim
##    ausgewachsenen nur den normalen.
##  * KATAPULT: ein Volltreffer (Einschlag im Koerperkreis) macht umso mehr
##    Schaden, je groesser der Golem ist: vom normalen Schockschaden (30) bei
##    Startgroesse linear bis GOLEM_SIEGE_DAMAGE_MAX kurz vor 100 m. Der
##    ausgewachsene nimmt hoechstens GOLEM_SIEGE_DAMAGE_FULL_SIZE.
const GOLEM_BURN_DPS: float = 5.0
const GOLEM_LIGHTNING_MULT: float = 2.0
const GOLEM_SIEGE_DAMAGE_MAX: int = 80
const GOLEM_SIEGE_DAMAGE_FULL_SIZE: int = 40
## Golem gegen Golem (Nutzervorgabe 2026-11-23): die Angriffe eines Golems (Stand, Sitz, Trampeln, Sitzschaden)
## machen anderen Golems mehr Schaden, je groesser der ANGREIFENDE Golem ist — Stuetzpunkte [Koerperhoehe m,
## Faktor], dazwischen linear, darueber der letzte Wert. `Golem.golem_damage_mult`.
const GOLEM_VS_GOLEM_DAMAGE_MULT: Array = [[GOLEM_HEIGHT, 1.0], [80.0, 4.0], [120.0, 6.0]]
## Abstand, den andere grosse Koerper (Fahrzeuge, Golems) zum Golem halten
## (2,0 -> 1,5 mit dem schlanken Koerper, -> 1,125 mit der kleineren Koerperbox,
## beides 2026-11-15).
const GOLEM_SEPARATION: float = 1.0

# --- Daemonengolem (beschworene Einheit, Zauber 14, 2026-11-16) ---
## Ein zweiter Golem (Nutzervorgabe 2026-11-16, scripts/units/demon_golem.gd): die
## Figur mit den Jeansschuhen, muskuloeser und gedrungen. Er erbt alles vom Golem
## (Angriffe, Haltung, Zielwahl, Immunitaeten, Konter) und unterscheidet sich so:
##  * KEINE STUFEN, keine Lebenszeit. Er beginnt DEMON_GOLEM_START_HEIGHT (2 m)
##    klein und waechst je WACHSTUMSSTUFE um genau DEMON_GOLEM_GROWTH_HEIGHT (3 m,
##    kein Prozentwert; Nutzer 2026-11-17, vorher 1 m). Mit der 40. Stufe erreicht
##    er DEMON_GOLEM_MAX_HEIGHT (120 m, vorher 150 m) und zerfaellt; lebend wird
##    er hoechstens 119 m gross.
##  * Kills je Wachstumsstufe (Nutzervorgabe 2026-11-18): DEMON_GOLEM_GROWTH_KILLS (4), und alle
##    DEMON_GOLEM_GROWTH_KILLS_STEP (2) Stufen DEMON_GOLEM_GROWTH_KILLS_ADD (2) mehr — bis zur Stufe,
##    die ueber DEMON_GOLEM_SLOW_HEIGHT (60 m) fuehrt (20. Stufe, 62 m): Stufe 1-2 je 4, 3-4 je 6 ...
##    19-20 je 22. Danach je Stufenpaar 2 weniger: 21-22 je 20 ... 39-40 je 2 (mindestens 1).
##    Seit der Start-Stufe (DEMON_GOLEM_START_STEPS): 62 m nach 238 Kills, 119 m nach 476, Tod nach 478
##    (davor 260 / 478 / 480; bis 2026-11-18: einer mehr alle 2 Stufen,
##    540 Kills).
##  * Ziele: ab DEMON_GOLEM_SLOW_HEIGHT nur noch +1 alle DEMON_GOLEM_SLOW_TARGETS_STEP (2) Stufen
##    statt +DEMON_GOLEM_GROWTH_TARGETS je Stufe (Nutzervorgabe 2026-11-18): 62 m 43, 119 m 52 (seit 2026-11-23,
##    2 statt 3 je Stufe; vorher 63 / 72).
##  * Alles je Stufe wurde 2026-11-17 VERDREIFACHT (Leben, Dauerheilung, Schaden,
##    Ziele, Heilung beim Wachsen) — bei 3 m je Stufe ist der Zuwachs JE METER
##    derselbe wie vorher.
##  * Bis 2026-12-07 GEDRUNGEN: bei gleicher Hoehe 25 % breiter und tiefer als der Golem
##    (DEMON_GOLEM_WIDTH_FACTOR: Modell, Koerperbox, Reichweiten, Flaechen, Auswahlring).
##    Seit dem neuen Modell (normale Proportionen) und der Breite 1 fuer alle Golems
##    (Nutzervorgabe 2026-12-07) entfallen; sein Balancing folgt eigens.
##  * Alles, was beim Golem an der GROESSE haengt, nimmt dieselbe Formel mit seiner
##    Groesse (Hoehe / GOLEM_HEIGHT): Reichweite, Laenge der Tritt-Schneise,
##    Aufschlagpunkt, Tempo, Takt, Haltungswechsel, Drehrate, Trampel- und
##    Sprungschaden, Katapult-Volltreffer. Die FLAECHEN (Radius von Handschlag und
##    Trommeln, Breite der Schneise) wachsen wie beim Golem NACH Stufe 7, und zwar
##    von Anfang an: je 3 % Koerper 0,75 % (Handschlag 1,4 %); bei 4,7 m sind sie so
##    gross wie die eines frischen Golems.
##  * Je Wachstumsstufe: +DEMON_GOLEM_GROWTH_MAX_HP Lebensobergrenze (Start
##    DEMON_GOLEM_HP), +DEMON_GOLEM_GROWTH_REGEN Leben/s Dauerheilung,
##    +DEMON_GOLEM_GROWTH_TARGETS Ziele (Grundzahl, Start DEMON_GOLEM_TARGETS; die
##    Anteile je Angriff wie beim Golem), und Schaden: Handschlag +0,75, Tritt +0,8,
##    Trommeln +1 fuer alle drei Schlaege zusammen. Startschaden: die Haelfte des
##    Golems plus DEMON_GOLEM_START_*_BONUS (2026-11-16: Handschlag +3, Tritt +2,
##    Trommeln +3 fuer alle drei Schlaege) — 15,5 / 24,5 / 24. Bruchteile zaehlen
##    mit, gerundet wird beim Treffer.
##  * UNTERHALT (Nutzervorgabe 2026-11-16): solange er lebt, kostet er
##    (bis 2026-11-18) 5 Mana je Sekunde, seitdem der Unterhalt aller Golems (GOLEM_MANA_UPKEEP_*) — wie die Foersterei ein Anspruch auf
##    das laufende Einkommen, VOR dem Aufladen der Zauber. Verdient der Stamm weniger,
##    nimmt er das ganze Einkommen (es gibt keinen Manavorrat und keine Schuld, die
##    nach seinem Tod weiterliefe).
##  * Kill (Nutzer 2026-11-17): er heilt die LEBENSOBERGRENZE des Opfers, die
##    Haelfte (abgerundet) sofort, den Rest ueber DEMON_GOLEM_KILL_HEAL_DURATION
##    Sekunden, stapelbar. Hat das Opfer keine Lebenspunkte (Gebaeude, Fahrzeug,
##    Belohnung der Ritualkammer), gibt es DEMON_GOLEM_KILL_HEAL sofort und
##    DEMON_GOLEM_KILL_HEAL_OVER_TIME ueber die Zeit (die alten 25).
##  * ALLES 15 % SCHNELLER als beim Golem GLEICHER GROESSE: Abklingzeit, Ausholzeit,
##    Animationen und Haltungswechsel mal (1 - DEMON_GOLEM_ATTACK_SPEEDUP), das
##    Lauftempo mal (1 + DEMON_GOLEM_MOVE_SPEEDUP) (Nutzer 2026-11-17; vorher
##    liefen Haltungswechsel und Tempo wie beim Golem, mindestens 4 m/s — die
##    Untergrenze ist entfallen). Bei 80 m 2,55 statt 3 s Takt. Der Takt laeuft
##    ueber 80 m hinaus im selben Anstieg weiter (119 m: 3,08 s) und unter 4,7 m
##    entsprechend zurueck.
##  * Ab DEMON_GOLEM_AIR_HEIGHT (20 m) schlaegt er nach Luftschiffen; ab
##    DEMON_GOLEM_GIANT_HEIGHT (30 m) gilt das Riesenpaket des Golems: Boden
##    einebnen, gerade Wege, Gebaeude niedertrampeln, Fahrzeuge treffen. Kollision
##    mit Einheiten ignorieren und trampeln seit 2026-12-12 wie alle Golemins ab
##    der ersten Stufe (GOLEM_TRAMPLE_STAGE), also schon beim Beschwoeren.
##  * Er wird NIE gehaertet (kein "ausgewachsen"): Feuer, doppelter Blitz und der
##    wachsende Katapultschaden bleiben seine Schwaechen bis zum Ende.
##  * Untergrenze, solange er klein ist (Annahme 2026-11-16): Aggro mindestens
##    MELEE_AGGRO_RADIUS. (Die Tempo-Untergrenze von 4 m/s ist 2026-11-17 entfallen:
##    bei 2 m laeuft er 2,6 m/s.)
##  * Sein Handschlag-Radius waechst als Groesse hoch DEMON_GOLEM_SLAM_EXPONENT —
##    fest auf dem Wert von vor 2026-11-17, damit die Umstellung des Golems auf
##    80 m ihn nicht veraendert.
## Die Werte aller Groessen druckt tests/diag_demon_golem_values.gd.
const DEMON_GOLEM_HP: int = 500   # 400 -> 500 (Nutzervorgabe 2026-11-16)
## Die Stufen zaehlen ab 2 m (DEMON_GOLEM_START_HEIGHT); seit 2026-11-18 (Nutzervorgabe) wird er aber mit
## DEMON_GOLEM_START_STEPS Stufen beschworen, also 5 m gross und mit allen Boni dieser Stufe (Leben,
## Heilung, Schaden, Ziele, Groesse). Die Kill-Schwellen ruecken um diese Stufe weiter: die erste und
## zweite Stufe danach kosten je 4 Kills, dann 6, 6, 8, 8 ...
const DEMON_GOLEM_START_HEIGHT: float = 2.0
const DEMON_GOLEM_START_STEPS: int = 1
const DEMON_GOLEM_GROWTH_HEIGHT: float = 3.0
const DEMON_GOLEM_MAX_HEIGHT: float = 120.0
const DEMON_GOLEM_GROWTH_KILLS: int = 4
const DEMON_GOLEM_GROWTH_KILLS_STEP: int = 2
const DEMON_GOLEM_GROWTH_KILLS_ADD: int = 2
const DEMON_GOLEM_SLOW_HEIGHT: float = 60.0
const DEMON_GOLEM_SLOW_TARGETS_STEP: int = 2
const DEMON_GOLEM_GROWTH_MAX_HP: int = 20   # 15 -> 20 (Nutzervorgabe 2026-11-18)
const DEMON_GOLEM_GROWTH_REGEN: float = 0.5   # 0,45 -> 0,5 (Nutzervorgabe 2026-11-18)
const DEMON_GOLEM_DAMAGE_SHARE: float = 0.5
const DEMON_GOLEM_START_SLAM_BONUS: float = 3.0
const DEMON_GOLEM_START_KICK_BONUS: float = 2.0
const DEMON_GOLEM_START_DRUM_BONUS: float = 3.0
## Unterhalt ALLER Golems (Nutzervorgabe 2026-11-18, ersetzt die 5 Mana/s des Daemonengolems): solange er
## lebt, ein Anteil des Brutto-Manaeinkommens seines Stammes (Tribe.mana_rate: Bevoelkerung; Boni wie die der
## Ritualkammer zaehlen nicht) plus GOLEM_MANA_UPKEEP_FLAT je Sekunde — wie die Foersterei ein Anspruch auf das
## laufende Einkommen, bevor die Zauber laden (Golem._pay_upkeep).
const GOLEM_MANA_UPKEEP_SHARE: float = 0.08            # Golem und Daemonengolem
const GENESIS_GOLEM_MANA_UPKEEP_SHARE: float = 0.05
const GOLEM_MANA_UPKEEP_FLAT: float = 2.0
const DEMON_GOLEM_GROWTH_SLAM_DAMAGE: float = 2.25
const DEMON_GOLEM_GROWTH_KICK_DAMAGE: float = 2.4
## 1,0 -> 1,2 (Nutzervorgabe 2026-11-16): mit +1 wuchs das Trommeln langsamer als der
## Handschlag (+0,75 bei 1,44-mal so schnellem Takt = effektiv +1,08) und war ab ~22 m
## je Einzelziel schwaecher - er trommelte spaeter nie mehr.
## 2026-11-17 alle Zuwaechse je Stufe verdreifacht (1,2 -> 3,6 usw.).
const DEMON_GOLEM_GROWTH_DRUM_DAMAGE: float = 3.6
const DEMON_GOLEM_TARGETS: int = 3
## Ziele je Wachstumsstufe bis DEMON_GOLEM_SLOW_HEIGHT (Nutzervorgabe 2026-11-23: 2 statt 3).
const DEMON_GOLEM_GROWTH_TARGETS: int = 2
## Ziele des Genesisgolems je Daemonen-Stufe seiner Kampfgroesse (combat_demon_steps; Nutzervorgabe 2026-11-23:
## 2 statt 3, also 4/9 Ziel je Meter statt 2/3).
const GENESIS_GOLEM_TARGETS_PER_DEMON_STEP: int = 2
const DEMON_GOLEM_KILL_HEAL: int = 10
const DEMON_GOLEM_KILL_HEAL_OVER_TIME: int = 15   # 10 -> 15 (Nutzervorgabe 2026-11-16)
const DEMON_GOLEM_KILL_HEAL_DURATION: float = 5.0
## Je WACHSTUMSSTUFE heilt er zusaetzlich DEMON_GOLEM_GROWTH_HEAL sofort und
## DEMON_GOLEM_GROWTH_HEAL_OVER_TIME ueber DEMON_GOLEM_GROWTH_HEAL_DURATION Sekunden
## (Nutzervorgabe 2026-11-16), auf die schon angehobene Lebensobergrenze und neben der
## Heilung des Kills, der die Stufe gebracht hat.
const DEMON_GOLEM_GROWTH_HEAL: int = 90   # 30 -> 90 (Nutzervorgabe 2026-11-17)
const DEMON_GOLEM_GROWTH_HEAL_OVER_TIME: int = 135   # 45 -> 135 (Nutzervorgabe 2026-11-17)
const DEMON_GOLEM_GROWTH_HEAL_DURATION: float = 5.0
const DEMON_GOLEM_ATTACK_SPEEDUP: float = 0.15
const DEMON_GOLEM_MOVE_SPEEDUP: float = 0.15
## Er dreht sich auch 15 % schneller als der Golem gleicher Groesse, im Stand und im Sitzen
## (Nutzer 2026-11-18; die Untergrenze im Sitzen also 10,9 Grad/s).
const DEMON_GOLEM_TURN_SPEEDUP: float = 0.15
## = log(12 / 2,6 / 2,214) / (53 * log(1,03)): der Exponent, den der Golem bis
## 2026-11-17 (100 m, 53 Schritte zu 3 %) fuer seinen Handschlag hatte.
const DEMON_GOLEM_SLAM_EXPONENT: float = 0.4687749
const DEMON_GOLEM_AIR_HEIGHT: float = 20.0
const DEMON_GOLEM_GIANT_HEIGHT: float = 30.0

# --- Genesisgolem (beschworene Einheit, Zauber 15, Nutzervorgabe 2026-11-17) ---
## Der dritte Golem (scripts/units/genesis_golem.gd), vorerst mit dem Modell des
## Golems. Er waechst NICHT durch Kills:
##  * Start GENESIS_GOLEM_START_HEIGHT (5 m), GENESIS_GOLEM_HP (1000) Leben, keine
##    Lebenszeit.
##  * STUFEN aus eigenen Braves: jeder Brave, den eine Huette des Stammes erzeugt,
##    geht an einen Genesisgolem des Stammes (seit 2026-11-22 zugeteilt, vorher geteilt).
##    GENESIS_GOLEM_STAGE_BRAVES je Stufe (8 Stufen, zusammen 154; 2026-11-17 fiel
##    die neunte weg), jede Stufe +GENESIS_GOLEM_STAGE_HEIGHT (3,5 m, Stufe 8 =
##    33 m; 2026-11-17 erst 5 -> 4, dann 3,5 m), +GENESIS_GOLEM_STAGE_MAX_HP
##    Leben, +GENESIS_GOLEM_STAGE_REGEN Leben/s.
##  * Startwerte: Schaden wie der frisch beschworene Daemonengolem (15,5 / 24,5 / 24),
##    Reichweite, Flaechen und Ziele wie der frische Golem. Mit der Groesse steigen
##    Schaden, Flaechen, Reichweite, Zielzahl und Trampelschaden wie beim
##    Daemonengolem JE METER (dessen Zuwachs je Stufe / DEMON_GOLEM_GROWTH_HEIGHT),
##    aber nur GENESIS_GOLEM_GROWTH_SHARE (2/3) so stark.
##  * Ab Stufe GENESIS_GOLEM_GIANT_STAGE (4, vorher 5): Boden einebnen, Luftschlag. Kollision mit
##    Einheiten ignorieren und trampeln seit 2026-12-12 wie alle Golemins ab Stufe GOLEM_TRAMPLE_STAGE (1).
##  * HOLZ: er faellt Baeume (Rechtsklick, B-Bereich) mit einem Schlag und bekommt
##    deren Holz plus GENESIS_GOLEM_HARVEST_BONUS (50 %, abgerundet); ab Stufe
##    GENESIS_GOLEM_TRAMPLE_WOOD_STAGE (7, vorher 8) auch beim Trampeln. Das Holz traegt er bei
##    sich; Braves holen es wie von einem Stapel. Bleibt es GENESIS_GOLEM_WOOD_IDLE_TIME
##    (30 s) unberuehrt und kommt keins dazu, verbraucht er GENESIS_GOLEM_WOOD_BURN_RATE
##    (15) Holz je Sekunde und waechst dabei um GENESIS_GOLEM_WOOD_GROWTH_RATE (2 %)
##    je Sekunde, bis GENESIS_GOLEM_MAX_HEIGHT (100 m, vorher 200 m); je Meter daraus
##    +GENESIS_GOLEM_WOOD_HP_PER_M Leben und +GENESIS_GOLEM_WOOD_REGEN_PER_M Leben/s.
const GENESIS_GOLEM_HP: int = 1000
const GENESIS_GOLEM_START_HEIGHT: float = 5.0
const GENESIS_GOLEM_STAGE_HEIGHT: float = 3.5
const GENESIS_GOLEM_STAGE_BRAVES: Array[int] = [10, 12, 14, 17, 20, 23, 27, 31]
const GENESIS_GOLEM_STAGE_MAX_HP: int = 40
const GENESIS_GOLEM_STAGE_REGEN: float = 2.0
## Nutzervorgabe 2026-11-22: jeder Brave geht an GENAU EINEN Genesisgolem des Stammes (den mit den wenigsten
## Braves; vorher bekam jeder einen Anteil) und heilt ihn um GENESIS_GOLEM_BRAVE_HEAL sofort und
## GENESIS_GOLEM_BRAVE_HEAL_OVER_TIME ueber GENESIS_GOLEM_BRAVE_HEAL_DURATION Sekunden (stapelbar).
## Nutzervorgabe 2026-11-23: 15 + 15 (vorher 30 + 30, zusammen 60); seit 2026-12-11 10 + 10.
const GENESIS_GOLEM_BRAVE_HEAL: int = 10
const GENESIS_GOLEM_BRAVE_HEAL_OVER_TIME: int = 10
const GENESIS_GOLEM_BRAVE_HEAL_DURATION: float = 5.0
## Holz abliefern (Nutzervorgabe 2026-11-23, `GenesisGolem.order_deliver_wood`): er legt es vor der Tuer ab,
## sobald die Tuer hoechstens Koerperradius + Reichweite (mindestens diese) von ihm entfernt ist; nach so
## vielen Sekunden ohne Ankunft gibt er auf.
const GENESIS_GOLEM_DELIVER_MIN_REACH: float = 3.0
const GENESIS_GOLEM_DELIVER_GIVE_UP: float = 90.0
## Heimweg nach dem Faellen (Nutzervorgabe 2026-11-26, `GenesisGolem._return_home`): ist die Tuer des
## naechsten eigenen Gebaeudes weiter als Koerperradius + so viele Meter weg, laeuft er dorthin zurueck.
const GENESIS_GOLEM_HOME_RADIUS: float = 6.0
## Ab dieser Koerperhoehe ist er gehaertet wie der ausgewachsene Golem (Nutzervorgabe 2026-11-22):
## Brand 5/s, einfacher Blitz, hoechstens GOLEM_SIEGE_DAMAGE_FULL_SIZE je Katapult-Volltreffer.
const GENESIS_GOLEM_HARDEN_HEIGHT: float = 100.0
const GENESIS_GOLEM_GROWTH_SHARE: float = 2.0 / 3.0
const GENESIS_GOLEM_GIANT_STAGE: int = 4
const GENESIS_GOLEM_TRAMPLE_WOOD_STAGE: int = 7
## Ab dieser Koerperhoehe trampelt er auch Gebaeude und Bodenfahrzeuge nieder (Nutzervorgabe 2026-11-23: ab Stufe 8,
## wenn er 30 m gross ist).
const GENESIS_GOLEM_STRUCTURE_TRAMPLE_HEIGHT: float = 30.0
## Ab dieser Koerperhoehe laeuft er wie der Gigant gerade Linien (Golem.walks_straight, Klippenregel
## GOLEM_GIANT_STEP_SHARE; Nutzervorgabe 2026-12-07: ab 30 m, also ab Stufe 8). Der Rest des Riesenpakets
## (is_giant) bleibt ihm verwehrt.
const GENESIS_GOLEM_STRAIGHT_HEIGHT: float = 30.0
const GENESIS_GOLEM_HARVEST_BONUS: float = 0.5
## Nutzervorgabe 2026-11-17: seine Aggroreichweite ist die halbe der anderen Golems
## (gleicher Groesse), und ein Gebaeude, das er zerstoert, bringt ihm diesen Anteil
## seiner Baukosten als Holz (abgerundet).
const GENESIS_GOLEM_AGGRO_SHARE: float = 0.5
const GENESIS_GOLEM_BUILDING_WOOD_SHARE: float = 0.5
## Nutzervorgabe 2026-12-07: ein Fahrzeug, das er zerstoert (Trampeln, Sitzen, Luftschlag, Kopfstoss),
## bringt ihm diesen Anteil seiner Holzkosten (abgerundet): Katapult 6 -> 3, Feuerramme 3 -> 1,
## Luftschiff 7 -> 3 (GenesisGolem.vehicle_wood, CrewedVehicle.build_wood).
const GENESIS_GOLEM_VEHICLE_WOOD_SHARE: float = 0.5
const GENESIS_GOLEM_WOOD_IDLE_TIME: float = 30.0
const GENESIS_GOLEM_WOOD_BURN_RATE: float = 15.0
const GENESIS_GOLEM_WOOD_GROWTH_RATE: float = 0.01   # 2 % -> 1 % je Sekunde (Nutzervorgabe 2026-11-18)
const GENESIS_GOLEM_MAX_HEIGHT: float = 100.0
const GENESIS_GOLEM_WOOD_HP_PER_M: float = 20.0   # 2 -> 3 -> 4 (2026-11-18) -> 20 (Nutzervorgabe 2026-11-22)
const GENESIS_GOLEM_WOOD_REGEN_PER_M: float = 1.0   # 0,15 -> 0,3 (2026-11-18) -> 1,0 (Nutzervorgabe 2026-11-22)
## Abstand des mitgefuehrten Holzstapels vor seinem Koerperrand (Annahme): dort
## erreichen ihn die Braves, ohne unter den Koerper zu muessen.
const GENESIS_GOLEM_PILE_GAP: float = 0.8
## Holz in die Holzstation schleppen (Nutzervorgabe 2026-12-06, `BuildingManager._recruit_golem_haulers`,
## `Brave.order_golem_haul`): liegt der Stapel eines Genesisgolems hoechstens so weit (Meter) vom Rand
## einer eigenen Holzstation mit freiem Platz, tragen untaetige Braves sein Holz hinein, bis er leer oder
## die Station voll ist. Reichweite 24 m = so weit holen Baustellen-Arbeiter einen Stapel
## (Brave.PILE_PREFER_RADIUS, Annahme). Rang UNTER Baustellen, Ausbauten und Werkstaetten: die nehmen
## die Schlepper vorweg, und solange eine davon in dieser Reichweite seines Stapels Holz braucht, ruht
## das Schleppen (`GenesisGolem.wood_wanted_nearby`).
const GENESIS_GOLEM_DEPOT_HAUL_RANGE: float = 24.0
## Hoechstens so viele Schlepper je Holzstation (Annahme).
const GENESIS_GOLEM_DEPOT_HAULERS: int = 4

# --- Engelsgolemin (beschworene Einheit, Zauber 17, Nutzervorgabe 2026-12-19, Stufen seit 2026-12-21) ---
## Der Ballettgolem aus der Figuren-Werkstatt (scripts/units/angel_golem.gd). Seit 2026-12-21 (Nutzer) eigene
## Stufen: sie waechst NUR durch Opfer in einer Ritualkammer ihres Stammes, nicht durch Kills.
##  * Jedes Opfer zaehlt fuer EINE Engelsgolemin des Stammes (mehrere teilen sich die Opfer reihum,
##    RitualChamber.angel_for), immer — auch wenn die Kammer auf Mana steht —, zusaetzlich zu dem, was
##    die Opfer sonst bringen (Kill fuer eine andere Golemin oder Mana). Es heilt sofort
##    ANGEL_GOLEM_SACRIFICE_HEAL und verlaengert die Lebenszeit um ANGEL_GOLEM_SACRIFICE_LIFE.
##  * Stufe s kostet ANGEL_GOLEM_SACRIFICES_FIRST + ANGEL_GOLEM_SACRIFICES_RISE * (s - 1) Opfer (10, 11, ...,
##    40; bis Stufe 31 zusammen 775).
##  * Groesse: Start ANGEL_GOLEM_START_HEIGHT, je Stufe ANGEL_GOLEM_STAGE_GROWTH groesser bis
##    ANGEL_GOLEM_FAST_GROWTH_HEIGHT (Stufe 17 genau 60 m), danach ANGEL_GOLEM_LATE_GROWTH_M je Stufe bis
##    ANGEL_GOLEM_SLOW_GROWTH_HEIGHT (Stufe 19, 80 m), ab da ANGEL_GOLEM_SLOW_GROWTH_M bis ANGEL_GOLEM_MAX_HEIGHT
##    (Stufe 31, 140 m; Nutzervorgabe 2026-12-22, vorher 10 m je Stufe bis 200 m).
##  * Leben ANGEL_GOLEM_HP + ANGEL_GOLEM_STAGE_HP je Stufe (3060 auf Stufe 31), Heilung ANGEL_GOLEM_BASE_REGEN
##    + ANGEL_GOLEM_STAGE_REGEN je Stufe (103 LP/s auf Stufe 31), jeder Stufenaufstieg heilt ANGEL_GOLEM_STAGE_HEAL.
##  * Lebenszeit GOLEM_LIFETIME (180 s), NIE unbegrenzt. Kills zaehlen nur mit (Nutzervorgabe 2026-12-29): keine
##    Heilung, keine Lebenszeit, kein Wachstum (vorher GOLEM_HP_PER_KILL und GOLEM_LIFE_PER_KILL je Kill).
##  * Schaden (Nutzervorgabe 2026-12-21): der Startgolemin (Stufe 0) plus ANGEL_GOLEM_STAGE_DAMAGE je Stufe
##    (Handschlag, Tritt, Luftschlag +3, Trommeln +4), hoechstens ANGEL_GOLEM_MAX_DAMAGE (70 / 100 / 110 / 70).
##    Im Sitzen wie bei Daemonen- und Genesisgolemin nur die Stufen, die bei mindestens 30 m beginnen, und nie
##    mehr dazu, als im Stand bis zur Obergrenze dazukommt. Trampeln aus der Hoehe wie bei jeder Golemin.
##  * Ziele: die der Startgolemin (5) + ANGEL_GOLEM_STAGE_TARGETS (2) je Stufe — 67 auf Stufe 31.
##  * Schlagflaechen: Radius und Breite ANGEL_GOLEM_AREA_FACTOR (0,85) der gleich grossen Golemin, in jeder
##    Groesse, im Stand und im Sitzen (getroffene Flaeche ~28 % kleiner). Trampel- und Sprungkreis bleiben
##    am Koerper.
##  * Riesenpaket der Golemin ab ANGEL_GOLEM_GIANT_HEIGHT (Stufe 12, 32,1 m), gehaertet (Brand, Blitz,
##    Katapult) ab ANGEL_GOLEM_HARDENED_HEIGHT (Stufe 17); nach Luftschiffen schlaegt sie ab der Hoehe der
##    Golemin auf Stufe 6 (14,1 m).
##  * ANGEL_GOLEM_MOVE_SPEEDUP schneller in JEDER Groesse: Lauftempo und Drehrate x 1,2, Haltungswechsel,
##    Hinsetzen/Aufstehen und Krebsgang x 0,8 der Zeit der gleich grossen Golemin.
##  * Sprung (Nutzervorgabe 2026-12-29): Abklingzeit und Clip x ANGEL_GOLEM_STOMP_COOLDOWN_FACTOR. Keine
##    Mindestzeit zwischen zwei Haltungswechseln (GOLEM_STANCE_MIN_TIME gilt fuer sie nicht), und sie richtet
##    sich aus der gebueckten Haltung auf, um zu springen, wenn sich das samt Aufstehen lohnt.
##  * Zauber SPELL_ANGEL_GOLEM_CHARGE_COST (1000 Mana), Unterhalt ANGEL_GOLEM_MANA_UPKEEP_SHARE des
##    Einkommens + ANGEL_GOLEM_MANA_UPKEEP_FLAT je Sekunde. Kein Overdrive.
const ANGEL_GOLEM_START_HEIGHT: float = 6.0
const ANGEL_GOLEM_STAGE_GROWTH: float = 0.15
const ANGEL_GOLEM_FAST_GROWTH_HEIGHT: float = 60.0
const ANGEL_GOLEM_LATE_GROWTH_M: float = 10.0
const ANGEL_GOLEM_SLOW_GROWTH_HEIGHT: float = 80.0
const ANGEL_GOLEM_SLOW_GROWTH_M: float = 5.0
const ANGEL_GOLEM_MAX_HEIGHT: float = 140.0   # 200 until 2026-12-22 (user spec)
const ANGEL_GOLEM_SACRIFICES_FIRST: int = 10
const ANGEL_GOLEM_SACRIFICES_RISE: int = 1
const ANGEL_GOLEM_HP: int = 1200
const ANGEL_GOLEM_STAGE_HP: int = 60
const ANGEL_GOLEM_BASE_REGEN: float = 10.0
const ANGEL_GOLEM_STAGE_REGEN: float = 3.0
const ANGEL_GOLEM_STAGE_HEAL: int = 200
const ANGEL_GOLEM_SACRIFICE_HEAL: int = 10
const ANGEL_GOLEM_SACRIFICE_LIFE: float = 7.0   # 10 until 2026-12-22, 8 until 2026-12-29 (user spec)
const ANGEL_GOLEM_GIANT_HEIGHT: float = 30.0
const ANGEL_GOLEM_HARDENED_HEIGHT: float = 60.0
const ANGEL_GOLEM_MOVE_SPEEDUP: float = 0.2
const ANGEL_GOLEM_STOMP_COOLDOWN_FACTOR: float = 0.8
const ANGEL_GOLEM_MANA_UPKEEP_SHARE: float = 0.10
const ANGEL_GOLEM_MANA_UPKEEP_FLAT: float = 4.0
const ANGEL_GOLEM_STAGE_TARGETS: int = 2
const ANGEL_GOLEM_STAGE_DAMAGE: Dictionary = {&"slam": 3, &"kick": 3, &"drum": 4, &"swat": 3}
const ANGEL_GOLEM_MAX_DAMAGE: Dictionary = {&"slam": 70, &"kick": 100, &"drum": 110, &"swat": 70}
const ANGEL_GOLEM_AREA_FACTOR: float = 0.85

# --- Feuerkrieger ---
const FIREWARRIOR_HP: int = 70   # 65 -> 70 (Nutzervorgabe 2026-11-17)
const FIREWARRIOR_SPEED: float = 4.0
## 8 -> 9 m (Nutzerentscheidung 2026-09-06 nach dem 200-gegen-200-Labor).
const FIREWARRIOR_FIRE_RANGE: float = 9.0
const FIREWARRIOR_FIRE_COOLDOWN: float = 1.4
const FIREWARRIOR_AGGRO_RADIUS: float = 13.0
## Schaden eines Feuerballs an Einheiten.
## 9 -> 10 (Nutzerentscheidung 2026-09-06, zweiter Labor-Schritt nach der Reichweite).
const FIREWARRIOR_FIREBALL_DAMAGE: int = 10
## Fluggeschwindigkeit (m/s) des Feuerkrieger-Feuerballs (zielsuchend).
const FIREWARRIOR_FIREBALL_SPEED: float = 12.0
## Verfolgt der Ball ein LUFTZIEL (geschleuderte Einheit, Zeppelin), gewinnt er
## kontinuierlich Tempo (m/s²) — mit dem Grundtempo holte er hochgeschleuderte
## Ziele kaum ein. Gedeckelt, damit er nicht durch das Ziel hindurchschießt.
const FIREWARRIOR_FIREBALL_AIR_ACCEL: float = 22.0
const FIREWARRIOR_FIREBALL_AIR_MAX_SPEED: float = 34.0
## Schaden eines Feuerballs an Gebäuden.
const FIREWARRIOR_BUILDING_DAMAGE: int = 5
## Nahkampf-Attackenchancen (Rest = Punch, s. Unit._roll_attack_kind). Neu
## 2026-09-07 (vorher die Standardwerte 0,15 / 0,20): Der Feuerkrieger ist im
## Nahkampf ein Draengler und Treter — die beiden Chancen summieren sich zu
## 1,0, der Faustschlag entfaellt damit BEWUSST vollstaendig (Nutzervorgabe).
const FIREWARRIOR_SHOVE_CHANCE: float = 0.4
const FIREWARRIOR_KICK_CHANCE: float = 0.6

# --- Prediger ---
## 90 -> 85 (Nutzerentscheidung 2026-09-06, Labor-Schritt 3).
const PREACHER_HP: int = 90   # 85 -> 90 (Nutzervorgabe 2026-11-17)
const PREACHER_SPEED: float = 4.0
const PREACHER_CONVERT_RANGE: float = 5.0
const PREACHER_MAX_TARGETS: int = 10
## Am resistenten Ziel einschließlich des Predigers, der den Vorlauf hält.
const PREACHER_MAX_AT_RESISTANT_TARGET: int = 3
## Bekehrdauer: pro Ziel zufällig aus [MIN, MAX] gewürfelt.
const PREACHER_CONVERT_TIME_MIN: float = 4.0
const PREACHER_CONVERT_TIME_MAX: float = 9.0
## Nahkampf-Attackenchancen (Rest = Punch): schubst viel häufiger als der
## Standard und tritt GAR NICHT (2026-09-07, vorher 0,5 / 0,1) — er draengt den
## Gegner weg, statt ihn zu verletzen. 40 % bleiben der Faustschlag.
const PREACHER_SHOVE_CHANCE: float = 0.6
const PREACHER_KICK_CHANCE: float = 0.0

# --- Schamanin ---
const SHAMAN_HP: int = 240              # 4 x Brave
const SHAMAN_SPEED: float = 4.0
const SHAMAN_MELEE_STRENGTH: float = 2.0   # 2 x Brave-Schaden
## Körpergröße der Fußeinheiten (Nutzervorgabe 2026-12-12): ein Größenfaktor für
## alle Sprite-Einheiten (Unit.sprite_scale). Er skaliert Sprite, Schatten,
## Klickfläche, Symbole über dem Kopf, Flammen, Hüpfen und die Abschusshöhen
## (Feuerball der Feuerkrieger, Feuerball-Zauber der Schamanin). Nur die
## Darstellung: Laufwege, Abstände, Reichweiten und Treffer bleiben, wie sie sind.
## Fahrzeuge und Golems zeichnen eigene Modelle und bleiben unverändert.
## Figurenhöhe bei Faktor 1: im 96-px-Bild (1,44 m) ist die Figur ~82 px hoch.
const UNIT_FIGURE_HEIGHT_AT_SCALE_1: float = 1.23
## Gezeichnete Körpergröße einer normalen Fußeinheit (vorher 1,23 m).
const UNIT_HEIGHT: float = 1.65
const UNIT_SPRITE_SCALE: float = UNIT_HEIGHT / UNIT_FIGURE_HEIGHT_AT_SCALE_1
## Die Schamanin wird größer gezeichnet als die übrigen Fußeinheiten, damit man
## sie in der Masse findet (Nutzervorgabe 2026-12-11 abends: 1,5-fach, ~1,85 m;
## seit 2026-12-12 2 m). Dieselben Bilder (64x96), also beim nahen Zoom gröber.
const SHAMAN_HEIGHT: float = 2.0
const SHAMAN_SPRITE_SCALE: float = SHAMAN_HEIGHT / UNIT_FIGURE_HEIGHT_AT_SCALE_1
## Abschusshöhe als Anteil der Körpergröße: Feuerball der Feuerkrieger aus der
## Hand (bisher 1,1 m bei 1,23 m) und Feuerball-Zauber der Schamanin (bisher
## 1,2 m bei ~1,85 m).
const FIREWARRIOR_THROW_HEIGHT_FRAC: float = 1.1 / 1.23
const SHAMAN_CAST_HEIGHT_FRAC: float = 1.2 / 1.845
## Wind-up vor dem Zauber-Release: die Zeit, in der die Schamanin die
## Zauberformel spricht (Phase 10b). Für alle Zauber gleich.
## Dauer der Zauber-Animation (Wind-up). Phase 10k-Nachtrag: 1,0 -> 0,5 s
## (Nutzervorgabe) — die Schamanin ist danach wieder frei, der EFFEKT tritt bei
## den schweren Zaubern erst spaeter ein (SPELL_EFFECT_DELAY_*).
const SHAMAN_CAST_TIME: float = 0.5
## Verzoegerung des Effekts NACH dem Wind-up. 0 = sofort (etwas schneller als
## vorher), MID = wie bisher insgesamt 1,0 s, LATE = 1,5 s fuer die schweren
## Zauber. Die Schamanin wartet nicht mit — ein kleiner Traeger auf der
## Projektilliste zuendet den Effekt (Muster FirestormShower).
const SPELL_EFFECT_DELAY_MID: float = 0.5
const SPELL_EFFECT_DELAY_LATE: float = 1.0
## Mana-Bonus (Anteil der Ladungskapazität) für den Stamm, der sie tötet.
## Schamanentötung: Der Töter bekommt diesen Anteil der MINÜTLICHEN
## Manaproduktion des getöteten Stammes einmalig auf seine aktiven
## Aufladeraten verteilt (Phase 10c; vorher 15 % der eigenen Ladungskapazität).
const SHAMAN_KILL_MANA_MINUTE_SHARE: float = 0.10
## Wartezeit bis zum Respawn am Reinkarnationsplatz.
const SHAMAN_RESPAWN_TIME: float = 20.0
## Zum Kartenstart erscheint die Schamanin aus dem Reinkarnationskreis (Nutzervorgabe
## 2026-12-12): nach dieser Wartezeit, in deren letzter REINCARNATION_LEVEL_DURATION-Sekunde
## der Boden um den Kreis eingeebnet wird (ReincarnationSite.summon_shaman).
const SHAMAN_START_SPAWN_DELAY: float = 2.0

# --- SCHAMANINNEN (Phase 10n, Nutzervorgabe 2026-12-11) ---
## Arbeitstempo je Gebäudeart (asset_kind) für den Stamm einer Schamanin, Schlüssel wie
## ShamanKind (&"werewolf", &"harpy", &"fox_mage", &"lamia"). 2.0 = doppelt so schnell:
## Ausbildungsgebäude zählen ihren Timer doppelt so schnell herunter (die Ausbildungszeit
## halbiert sich, das Mana läuft weiter je Sekunde, die Einheit kostet also die Hälfte),
## Werkstätten zählen die Arbeiter-Sekunden doppelt. Fehlt ein Eintrag, gilt 1.0
## (Tribe.building_speed).
const SHAMAN_BUILDING_SPEED: Dictionary = {
	&"werewolf": {
		&"warrior_camp": 2.0,   # Krieger in 1 statt 2 s
		&"forester": 2.0,       # 15 statt 30 Arbeiter-Sekunden je Baum
	},
	&"harpy": {
		&"workshop": 2.0, &"fireram_workshop": 2.0, &"airship_wharf": 2.0,   # halbe Bauzeit
		&"steam_factory": 2.0,   # Dampfpanzer, Bolzenwerfer Ausf. B (Nutzervorgabe 2026-12-22)
		&"training_hall": 2.0,   # Techniker in 3,5 statt 7 s
	},
	&"fox_mage": {
		&"ritual_chamber": 2.0,   # 0,75 statt 1,5 s je Opfer
	},
	&"lamia": {
		&"temple": 2.0,             # Prediger in 2 statt 4 s
		&"firewarrior_camp": 2.0,   # Feuerkrieger in 1,5 statt 3 s
	},
	&"fairy_queen": {
		&"animal_farm": 2.0,   # Tierzucht doppelt so schnell (Nutzervorgabe 2026-12-21)
	},
	&"dragon_maid": {
		&"sawmill": 2.0,       # Saegewerk doppelt so schnell (Nutzervorgabe 2026-12-21)
	},
}
## FEENKOENIGIN UND DRACHENMAID (Nutzervorgabe 2026-12-21, ersetzt das Konzept vom 2026-12-16):
## Beide sind SHAMAN_KIND_SIZE_MULT-mal so gross wie die anderen Schamaninnen (die Fee, weil sie schwebt;
## die Echse, weil sie groesser ist) — Shaman.sprite_scale.
const SHAMAN_KIND_SIZE_MULT: Dictionary = {&"fairy_queen": 1.1, &"dragon_maid": 1.1}
## Feenkoenigin selbst: fliegt ueber Klippen wie die Harpie (ohne Fallschaden, ohne eigene Fluganimation:
## sie schwebt ohnehin) und schwimmt wie die Lamia (ertrinkt nicht, gerade Linie uebers Wasser), sinkt dabei
## aber nicht ein (FAIRY_SWIM_SINK_FRAC, sie schwebt darueber). Stamm: der Huettenausbau kostet
## FAIRY_HUT_UPGRADE_DISCOUNT Holz weniger (4 -> 2, die Arbeit sinkt mit: 4 statt 8 Arbeiter-s), und neue
## Gebaeude haben keinen Abschluss (BUILD_FINISH_TIME faellt weg, Tribe.build_finish_time).
const FAIRY_SWIM_SINK_FRAC: float = 0.0
const FAIRY_HUT_UPGRADE_DISCOUNT: int = 2   # 1 until 2026-12-22 (user spec)
## Drachenmaid selbst: Feueratem statt aller Angriffe — der Flammenstoss der Feuerramme mit 4 normalen
## Leuten (FIRERAM_*: Stoss FIRERAM_FLAME_DURATION, Nachladen FIRERAM_COOLDOWN_FULL_CREW, 1-5 m, 5 Schaden +
## Brand, Gebaeude im Lavakontakt, Baeume und Stapel zuenden), eigene Leute verschont (Shaman._tick_breath,
## FlameBurst). Dauerhafter Feuerschutz: Brand hoechstens BUFF_FIRE_RESIST_DPS_CAP Leben/s.
## Stamm: Panzer reparieren sich ausserhalb des Kampfes DRAGON_TANK_REPAIR_MULT-mal so schnell
## (STEAM_TANK_REGEN_RATE 5 -> 10 Leben/s, Tribe.tank_repair_mult).
const DRAGON_TANK_REPAIR_MULT: float = 2.0
## Werwölfin selbst: Lebensobergrenze SHAMAN_HP + WEREWOLF_EXTRA_HP, Lauftempo
## SHAMAN_SPEED x WEREWOLF_SPEED_MULT, Nahkampf x WEREWOLF_MELEE_STRENGTH (statt
## SHAMAN_MELEE_STRENGTH; Shaman.apply_kind). Jeder Kill heilt sie um WEREWOLF_KILL_HEAL sofort und
## WEREWOLF_KILL_HEAL_OVER_TIME über WEREWOLF_KILL_HEAL_DURATION Sekunden, mehrere laufen nebeneinander
## wie bei der Dämonengolemin (Nutzervorgabe 2026-12-22, Shaman.on_kill; ersetzt die Dauerheilung von
## 3 Leben/s).
const WEREWOLF_EXTRA_HP: int = 60
const WEREWOLF_SPEED_MULT: float = 1.2   # +20 % (Nutzervorgabe 2026-12-22, vorher +15 %, zuerst +10 %)
const WEREWOLF_MELEE_STRENGTH: float = 4.0
const WEREWOLF_KILL_HEAL: int = 10
const WEREWOLF_KILL_HEAL_OVER_TIME: int = 10
const WEREWOLF_KILL_HEAL_DURATION: float = 5.0
## Lamia: alle Mitglieder ihres Stammes (was zur Bevölkerung zählt, auch sie selbst; keine Golems und
## Fahrzeuge) heilen IMMER LAMIA_REGEN Leben/s, auch im Kampf (Tribe.tick_healing); außerhalb des
## Kampfes kommt REGEN_RATE dazu, zusammen 6 (Nutzervorgabe 2026-12-22, am selben Tag 2 -> 1; davor +3
## nur außerhalb des Kampfes, dazu ein Bekehrschutz x 1,5, der entfallen ist).
const LAMIA_REGEN: float = 1.0
## Lamia selbst schwimmt (Nutzervorgabe 2026-12-12): sie ertrinkt nicht, schwimmt an
## der Wasseroberfläche und nimmt übers Wasser den geraden Weg. Im Wasser wird ihr
## Bild um diesen Anteil ihrer Körpergröße tiefer gezeichnet (2 m x 0,25 = 0,5 m),
## der Rest verschwindet unter der Wasserfläche (Unit.set_can_swim, _swim_drop).
const LAMIA_SWIM_SINK_FRAC: float = 0.25
## Harpie: ab Partiebeginn alle HARPY_WOOD_INTERVAL Sekunden (0:30, 1:00 …) HARPY_WOOD_AMOUNT Holz als
## Bodenstapel am Reinkarnationsplatz, nur solange sie lebt (die Zeit, in der sie tot ist, zählt nicht).
## Bis 2026-12-21 erst ab Minute 3 (HARPY_WOOD_START 180 s, Nutzervorgabe: entfällt).
const HARPY_WOOD_INTERVAL: float = 30.0
const HARPY_WOOD_AMOUNT: int = 2
## Harpie selbst fliegt über Klippen (Nutzervorgabe 2026-12-12): kreuzt die gerade Linie
## zum Ziel eine Klippe (aber kein Wasser, kein Gebäude, nicht den Rand der Scheibe) und
## ist der Fußweg mindestens HARPY_FLIGHT_DETOUR-mal so lang oder fehlt, nimmt sie die
## gerade Linie: sie läuft bis an die Klippe, fliegt nur über die Klippe (mit ihrem
## Lauftempo entlang der Flugbahn) und läuft dahinter weiter. Die Flugbahn ist die obere
## Hülle des Geländes (schräg die Klippe hinauf bzw. hinab), unterwegs bis zu
## HARPY_FLIGHT_LIFT Meter darüber. Im Flug gilt sie als in der Luft (Unit.is_airborne):
## Nahkampf erreicht sie nicht, Fernkampf und Zauber schon (Unit._plan_flight).
const HARPY_FLIGHT_DETOUR: float = 1.5
const HARPY_FLIGHT_LIFT: float = 0.6
## Klippenstrecken auf der Flugroute, die weniger als so viele Meter Boden trennen, fliegt
## die Harpie in einem Zug, statt dazwischen kurz zu landen (Nutzervorgabe 2026-12-12).
const HARPY_FLIGHT_MERGE_GAP: float = 1.0
## Fuchsmagierin: Mana je Sekunde zusätzlich, solange sie lebt (brutto, zählt also auch
## für den Golem-Unterhalt), und kürzere Wiederbelebung (ihr Tod bringt dem Töter seit 2026-12-22
## denselben Bonus wie jede Schamanin). Die Golems ihres Stammes haben den Golem-Overdrive (GOLEM_OVERDRIVE_*, Tribe.golem_overdrive; Nutzervorgabe
## 2026-12-15) — auch während sie tot ist.
const FOX_MAGE_MANA_RATE: float = 1.5
const FOX_MAGE_RESPAWN_TIME: float = 10.0
## Erscheint die Schamanin am Reinkarnationskreis (Nutzer 2026-12-06), wird der Kreis zuerst aus dem
## Wasser gehoben — auf mindestens REINCARNATION_MIN_ABOVE_WATER Meter ueber TerrainData.SEA_LEVEL,
## falls er tiefer abgesunken ist —, dann wird das Gelaende im Umkreis REINCARNATION_LEVEL_RADIUS
## (Radius um die Kreismitte) auf seine Hoehe gebracht (gehoben oder gesenkt). Ringsum schliesst
## eine Boeschung von hoechstens REINCARNATION_LEVEL_SLOPE Metern je Meter an das alte Gelaende an;
## andere Gebaeude (Grundflaeche + 1 Zelle) bleiben unberuehrt. Dauer REINCARNATION_LEVEL_DURATION.
const REINCARNATION_MIN_ABOVE_WATER: float = 1.0
const REINCARNATION_LEVEL_RADIUS: float = 7.0
const REINCARNATION_LEVEL_SLOPE: float = 1.0
const REINCARNATION_LEVEL_DURATION: float = 1.0

# --- Katapult (Belagerungswaffe) ---
const SIEGE_SPEED: float = 2.0          # langsamste Einheit
## Crew-Plätze: ab MIN_MOVE fährt es, ab MIN_FIRE schießt es (Cooldown skaliert
## bis zur vollen Crew, s. u.). Nicht direkt angreifbar — bekämpft wird die Crew.
const SIEGE_MAX_CREW: int = 6
const SIEGE_MIN_MOVE_CREW: int = 1
const SIEGE_MIN_FIRE_CREW: int = 2
## Abstand, ab dem eine zusteigende Einheit als "am Fahrzeug" gilt.
const SIEGE_BOARD_RANGE: float = 2.5
## Leine der Crew: weiter entfernte Mitglieder (Kampf) laufen zurück/steigen ab.
const SIEGE_CREW_LEASH: float = 8.0
## Zeitlimit für einen NOCH NICHT eingestiegenen Rekruten (alle Fahrzeuge).
## Bugfix nach Nutzertest: die Leine oben gilt nur für eingestiegene Mitglieder,
## ein Rekrut hatte also weder Leine noch Frist. Ein Zeppelin, dessen Bodenpunkt
## unerreichbar ist (über Wasser, andere Insel) oder der wegfliegt, sammelte so
## bis zu 6 „Geister-Rekruten" an: Plätze belegt, `boarded_count()` = 0 — das
## Fahrzeug galt überall als unbemannt/neutral und war weder angreifbar noch
## bemannbar. Wer es in dieser Zeit nicht an Bord schafft, kommt gar nicht.
const VEHICLE_CREW_BOARD_TIMEOUT: float = 45.0
## Neutral-Regel (2026-09-06): Ein Fahrzeug ohne HANDLUNGSFÄHIGE Besatzung
## (niemand in State.CREW an Bord — alle sitzen in Bekehrung, panieren, brennen,
## rollen oder kämpfen einzeln) ist neutral: kein Angriffsziel, fährt und feuert
## nicht. Ein Bodenfahrzeug, das so lange neutral bleibt, ohne dass die alte
## Besatzung zurückkehrt, darf danach von JEDEM bemannt (gekapert) werden —
## ein wirklich verlassenes (keine Crew zugeordnet) sofort. Luftschiffe sind
## sofort kaperbar, sobald niemand mehr an Deck ist.
const VEHICLE_NEUTRAL_TAKEOVER_TIME: float = 10.0
## „Mit Technikern besetzen" (Nutzervorgabe 2026-12-07): Knopf an eigenen Fahrzeugen.
## Freie Techniker des Stammes in diesem Umkreis um das Fahrzeug tauschen mit den
## Nicht-Technikern der Besatzung den Platz und füllen freie Plätze auf. Nicht im Kampf.
const VEHICLE_TECH_SWAP_RADIUS: float = 15.0
## Brenndauer des Fahrzeugs nach Feuerzauber-Treffer, dann versinkt das Wrack.
const SIEGE_VEHICLE_BURN_TIME: float = 3.0
const SIEGE_FIRE_RANGE: float = 16.0
## Nutzervorgabe 2026-11-23: Katapulte und die Feuerkrieger an Deck eines Luftschiffs reichen gegen
## Golems weiter — je volle GOLEM_RANGED_REACH_STEP Meter Golemhoehe +GOLEM_RANGED_REACH_BONUS Meter
## (nur gegen Golems; 31,3 m: +6 m, 80 m: +16 m). `Golem.ranged_reach_bonus`.
const GOLEM_RANGED_REACH_STEP: float = 10.0
const GOLEM_RANGED_REACH_BONUS: float = 2.0
## Ziele näher dran kann der Bogenschuss nicht treffen.
const SIEGE_MIN_RANGE: float = 3.0
const SIEGE_AGGRO_RADIUS: float = 22.0   # 20 -> 22 (Nutzervorgabe 2026-12-06)
## Schuss-Cooldown: 2 Crew -> MIN_CREW-Wert, volle Crew (6) -> FULL_CREW-Wert.
const SIEGE_COOLDOWN_MIN_CREW: float = 6.0
const SIEGE_COOLDOWN_FULL_CREW: float = 2.5   # 3,0 -> 2,5 (Nutzervorgabe 2026-12-06)
## Echte Drehrate des Rahmens (rad/s) wie bei der Feuerramme (Nutzervorgabe 2026-12-06; vorher drehte
## das Katapult sofort). Geschossen wird erst, wenn der Rahmen auf den Zielpunkt zeigt (Toleranz in rad).
const SIEGE_TURN_RATE: float = 2.0
const SIEGE_AIM_TOLERANCE: float = 0.15
## Vorhalt (Nutzervorgabe 2026-12-06): gegen eine EINHEIT zielt das Katapult dorthin, wo sie bei der
## Landung des Steins steht — Zielgeschwindigkeit x Flugzeit (Flugzeit = Entfernung / SiegeShot.SPEED).
## Die Geschwindigkeit wird aus der Positionsaenderung des Ziels geschaetzt — in den ersten
## SIEGE_LEAD_SMOOTH_TIME Sekunden als Mittelwert aller Messungen, danach gleitend ueber diese Zeit
## geglaettet (ab der ersten Messung unverzerrt) — und gedeckelt auf SIEGE_LEAD_MAX_SPEED (Spruenge durch Rollen,
## Wegstossen o. Ae. verfaelschen sonst den Vorhalt). Ein frisch erfasstes Ziel wird erst
## SIEGE_LEAD_MIN_TRACK Sekunden beobachtet, bevor geschossen wird.
const SIEGE_LEAD_SMOOTH_TIME: float = 0.15
const SIEGE_LEAD_MAX_SPEED: float = 8.0
const SIEGE_LEAD_MIN_TRACK: float = 0.2
## Kugel-Einschlag: Flächenschaden (Friendly Fire!) und Radius.
## Nutzervorgabe 2026-11-23: 20 Schaden in 3 m (vorher 15 = 1/4 Brave-Leben in 2 m).
const SIEGE_SHOT_SHOCK_DAMAGE: int = 30   # 20 -> 30 (Nutzervorgabe 2026-12-06: Brave in 2 statt 3 Treffern)
const SIEGE_SHOT_SHOCK_RADIUS: float = 3.5   # 3,0 -> 3,5 (Nutzervorgabe 2026-12-06; Luftschuss damit 7 m)
## Zerstörungsstufen, die ein Treffer einem Gebäude zufügt.
const SIEGE_SHOT_BUILDING_STAGES: int = 1
## Schaden pro Treffer an feindlichen Raidern im EIGENEN Gebäude (sie werden
## dabei rausgeworfen, nicht getötet — 1/2 Brave-Leben).
const SIEGE_SHOT_RAIDER_DAMAGE: int = 30
## Luftschuss (Ziel Luftschiff): Abfangradius um die Kugel und Flächenfaktor
## des Schockschadens (doppelte FLÄCHE -> Radius x sqrt(2)); keine Lava.
## INTERCEPT_RADIUS entscheidet, wie viele Zeppeline EIN Schuss trifft (jede
## Hülle mit Mittelpunkt im Radius bekommt einen Treffer) — die Schiffe sind
## ~2 m breit / 6 m lang, daher muss der Radius groß sein für Mehrfachtreffer.
const SIEGE_SHOT_AIR_INTERCEPT_RADIUS: float = 4.0
const SIEGE_SHOT_AIR_SPLASH_FACTOR: float = 4.0

# --- Feuerramme ---
const FIRERAM_SPEED: float = 3.0
## Crew: ab 1 fährt UND feuert sie (Cooldown skaliert bis zur vollen Crew).
const FIRERAM_MAX_CREW: int = 4
const FIRERAM_MIN_MOVE_CREW: int = 1
const FIRERAM_MIN_FIRE_CREW: int = 1
## Flammenstoß nach vorn: Rechteck LÄNGE x BREITE (Zellen). Einheiten NÄHER
## als MIN_RANGE stehen hinter der Düse — gegen sie hält die Ramme das Feuer
## (Gebäude direkt an der Wand brennen weiter, die Flammen reichen hin).
const FIRERAM_FIRE_RANGE: float = 5.0
const FIRERAM_MIN_RANGE: float = 1.0
## Flammenrechteck: Breite an der Düse (Anfang) und am Reichweitenende. Der
## Kegel fächert linear von FLAME_WIDTH auf FLAME_END_WIDTH auf.
const FIRERAM_FLAME_WIDTH: float = 2.0
const FIRERAM_FLAME_END_WIDTH: float = 3.0
## Dauer eines Flammenstoßes; danach Nachladen (1 Crew -> MIN, 4 Crew -> FULL).
const FIRERAM_FLAME_DURATION: float = 1.1
## Jeder Feuerstoss macht jeder getroffenen Einheit einmal FIRERAM_BURST_DAMAGE flach (Nutzervorgabe
## 2026-11-21) — auch wer aus dem Strahl laeuft und wieder hinein, erst der naechste Stoss trifft erneut.
## Der Brand kommt unveraendert dazu.
const FIRERAM_BURST_DAMAGE: int = 5
## Eigene Leute nehmen vom Flammenstoss keinen Flachschaden, nur den Brand
## (Nutzervorgabe 2026-12-12, siehe FRIENDLY_PROJECTILE_DAMAGE_MULT).
const FIRERAM_FRIENDLY_BURST_DAMAGE: int = 0
## Eigenbeschuss (Nutzervorgabe 2026-12-12): Geschosse von Katapult (Druckwelle) und
## Bolzenwerfer (Volltreffer, Streifschuss) machen Einheiten des eigenen Stammes nur
## diesen Anteil, aufgerundet. Feuer und Brand bleiben voll. Im Labor (Mix + 3
## Fahrzeuge) toeteten 3 Katapulte vorher 43 eigene Leute je Gefecht, 3 Bolzenwerfer 24.
const FRIENDLY_PROJECTILE_DAMAGE_MULT: float = 0.5
const FIRERAM_COOLDOWN_MIN_CREW: float = 3.0
const FIRERAM_COOLDOWN_FULL_CREW: float = 1.4
const FIRERAM_AGGRO_RADIUS: float = 12.0
## Echte Dreh-Rate des Rumpfs (rad/s); Stoß startet erst bei Ausrichtung
## innerhalb der Toleranz (rad) zum Ziel.
const FIRERAM_TURN_RATE: float = 2.0
const FIRERAM_AIM_TOLERANCE: float = 0.33
## Lava-Kontakt-Gutschrift pro Flammensekunde an Gebäuden. MUSS zusammen mit
## FLAME_DURATION >= LAVA_BUILDING_STAGE_TIME ergeben, sonst verfällt der
## Kontakt im Grace-Fenster (1 s) zwischen zwei Stößen und Gebäude nehmen
## nie eine Stufe: 1,1 s Flamme x 5.0 = 5,5 s Kontakt >= 5 s = 1 Zerstörungsstufe
## je Stoß (der Überschuss verfällt im Grace, eine 2. Stufe bräuchte >= 2 s Flamme).
const FIRERAM_FLAME_CONTACT_FACTOR: float = 5.0
## Feuerfestigkeit: die Ramme hält so viele FEUER-Treffer aus (pro Quelle/Attacke
## max. 1), bevor sie abbrennt; bemannt regeneriert sie 1 Treffer je REGEN_TIME.
## Physische Zerstörung (Wasser, Terrainriss, Tornado) bleibt sofort tödlich.
const FIRERAM_FIRE_LIVES: int = 3
const FIRERAM_LIFE_REGEN_TIME: float = 30.0
## Todesexplosion (nur Boden-Tode: Feuer, Terrainriss, Verlassen-Timeout —
## Ertrinken/Tornado nicht): Rechteck 2·HALF_WIDTH Zellen breit (3), FRONT
## Zellen vor und BACK Zellen hinter der Rumpf-Mitte. Trifft ALLES im Feld
## (auch die eigene, gerade freigelassene Crew): Einheiten DAMAGE +
## Feuerball-Rückstoß, Gebäude +1 Zerstörungsstufe, Fahrzeuge 1 Feuertreffer/
## Hüllentreffer. Gilt mit denselben Werten auch für den Bolzenwerfer, der schon
## beim ersten Feuertreffer explodiert statt abzubrennen (Nutzervorgabe 2026-12-11,
## CrewedVehicle.explodes_on_destruction / _death_blast).
const FIRERAM_DEATH_BLAST_DAMAGE: int = 30
const FIRERAM_DEATH_BLAST_FRONT: float = 2.0
const FIRERAM_DEATH_BLAST_BACK: float = 4.0
const FIRERAM_DEATH_BLAST_HALF_WIDTH: float = 1.5

# --- Fahrzeugszenarien (Nutzervorgabe 2026-12-12) ---
## Je ein Szenario für Katapult, Feuerramme und Bolzenwerfer (MatchConfig.vehicle_battle):
## eigene Armee aus Kriegern, Feuerkriegern und Predigern plus fünf voll mit Technikern
## besetzte Fahrzeuge der gewählten Art gegen eine angreifende Armee aus demselben Mix.
## Keine Basen, keine Schamaninnen; der Gegner marschiert nach VEHICLE_SCENARIO_ENEMY_DELAY los.
const VEHICLE_SCENARIO_ARMY: int = 100
const VEHICLE_SCENARIO_VEHICLES: int = 5
const VEHICLE_SCENARIO_ENEMIES: int = 200
const VEHICLE_SCENARIO_ENEMY_DELAY: float = 8.0

# --- Bolzenwerfer (bis 2026-12-11 "Armbrust-Flak"; Testeinheit, Nutzervorgabe 2026-12-11) ---
## Schnellfeuer-Armbrust mit Besatzung. Zum Feuern wird sie abgestellt
## (FLAK_DEPLOY_TIME), zum Fahren wieder aufgenommen (FLAK_PACK_TIME); im Stand
## schwenkt nur der Drehturm (FLAK_TURRET_*). Bolzen fliegen bis FLAK_BOLT_RANGE (= Angriffsreichweite),
## durchschlagen bis zu FLAK_BOLT_MAX_HITS Einheiten und landen dann im Boden;
## Gelände und Gebäude halten sie vorher auf. Friendly Fire wie das Katapult
## (nur die eigene Besatzung ist ausgenommen). Gebaut in der Luftschiffwerft
## (Kombiwerft seit 2026-12-11).
## 3,5 m/s, langsamer als ein Brave (Nutzervorgabe 2026-12-11 abends, vorher BRAVE_SPEED).
const FLAK_SPEED: float = 3.5
const FLAK_MAX_CREW: int = 4
const FLAK_MIN_MOVE_CREW: int = 1
const FLAK_MIN_FIRE_CREW: int = 2
## Angriffsreichweite (2026-12-11 abends: 14, vorher 13).
const FLAK_FIRE_RANGE: float = 14.0
## Fährt er ein Ziel an, rückt er bis hierhin heran, bevor er abstellt — so wechselt
## er nicht ständig zwischen Fahren und Abstellen, wenn das Ziel am Rand der
## Reichweite steht (Nutzervorgabe 2026-12-11 abends, wie der Krebsgang der Golemin).
const FLAK_CLOSE_IN_RANGE: float = 12.0
## Erst ab hier zielt er, gemessen ab der Turmachse: die Mündung liegt 0,38 m vor
## der Achse, etwas Spielraum dazu (Nutzervorgabe 2026-12-12; vorher 1,5 m ab der
## Wagenmitte, aus der Zeit ohne Turm).
const FLAK_MIN_RANGE: float = 0.5
## Automatische Zielsuche: Einheiten, sonst Gebäude in diesem Radius (Einheiten
## haben Vorrang); auto Ziele werden nur bis hierhin verfolgt (2026-12-11: 16).
const FLAK_AGGRO_RADIUS: float = 16.0
## So weit fliegt ein Bolzen, bevor er landet — so weit wie FLAK_FIRE_RANGE
## (2026-12-11 abends; vorher 1 m darüber hinaus).
const FLAK_BOLT_RANGE: float = 14.0
## 160 Schuss pro Minute (Nutzervorgabe 2026-12-12; 150 seit 2026-12-11, davor 180).
const FLAK_SHOT_INTERVAL: float = 60.0 / 160.0
## 25 Bolzen (Nutzervorgabe 2026-12-12 abends; davor am selben Tag 20, 30 seit 2026-12-11 abends, davor 40).
const FLAK_MAGAZINE: int = 25   # 40 -> 30 (2026-12-11 abends) -> 20 -> 25 (beide Nutzervorgabe 2026-12-12)
## Leeres Magazin: so lange wird mit voller Besatzung (4) nachgeladen. Dieselbe
## Zeit ohne Schuss (Fahrt oder Stand) füllt das Magazin ebenfalls auf.
const FLAK_RELOAD_TIME: float = 4.0
## Mit der Mindestbesatzung zum Feuern (2) dauert das Nachladen so viel länger;
## jedes weitere Besatzungsmitglied senkt den Faktor linear bis 1,0 bei voller
## Besatzung (Nutzervorgabe 2026-12-11 abends). Die Feuerrate hängt nicht an der
## Besatzung.
const FLAK_RELOAD_MULT_MIN_CREW: float = 2.0
## Verankern 1 s (Nutzervorgabe 2026-12-12, vorher 0,5); Aufnehmen bleibt 0,5 s.
const FLAK_DEPLOY_TIME: float = 1.0
const FLAK_PACK_TIME: float = 0.5
## Drehturm (Nutzervorgabe 2026-12-12, ersetzt FLAK_TURN_RATE_DEPLOYED 8,0): im Stand
## bleibt der Wagen stehen, nur die Armbrust schwenkt, bis FLAK_TURRET_ARC nach jeder
## Seite (200° nach vorn) mit FLAK_TURRET_TURN_RATE (rad/s). Liegt ein Ziel außerhalb,
## nimmt er die Stützen auf, dreht den Wagen mit FLAK_TURN_RATE darauf und stellt
## wieder ab. Fahrend dreht der Wagen wie die übrigen Fahrzeuge.
const FLAK_TURRET_ARC: float = 1.7453293   # 100°
## 5 rad/s, 180° in gut 0,6 s (Nutzervorgabe 2026-12-12; am selben Tag erst 3,0, dann 6,0).
const FLAK_TURRET_TURN_RATE: float = 5.0
const FLAK_TURN_RATE: float = 2.0
## Winkel (rad), bis auf den der Wagen auf ein Ziel außerhalb des Turmbogens gedreht
## wird, bevor er wieder abstellt. Fürs Feuern gilt seit 2026-12-12 FLAK_SWING_FIRE_OFFSET.
const FLAK_AIM_TOLERANCE: float = 0.08
## Techniker an Bord (Nutzervorgabe 2026-12-11): der erste wie bei der Feuerramme
## (Tempobonus TECHNICIAN_VEHICLE_SPEED_BONUS, Feuer-/Panik-/Bekehrungsresistenz);
## jeder weitere verkürzt das Nachladen um 20 % (additiv) und erhöht die
## Feuerrate um 15 % (additiv).
const FLAK_TECH_RELOAD_CUT_PER_EXTRA: float = 0.2
const FLAK_TECH_FIRERATE_PER_EXTRA: float = 0.15
## Der ERSTE Techniker an Bord: Angriffsreichweite und Bolzenflug +1 m (14 -> 15 m,
## Nutzervorgabe 2026-12-12, wie TECHNICIAN_SIEGE_RANGE_BONUS beim Katapult; weitere
## bringen keine). Das Heranfahren (FLAK_CLOSE_IN_RANGE, 12 m) bleibt.
const FLAK_TECH_RANGE_BONUS: float = 1.0
const FLAK_WOOD: int = 5

# Bolzen
const FLAK_BOLT_SPEED: float = 40.0
## 10 -> 15 -> 20 (beides Nutzervorgabe 2026-12-12).
const FLAK_BOLT_DAMAGE: int = 20
## Ausf. A, Ausf. B und Turmbolzen gegen Gebäude und gepanzerte Rümpfe.
const FLAK_BOLT_BUILDING_DAMAGE: int = 5
const FLAK_BOLT_VEHICLE_DAMAGE: int = 10
const FLAK_BOLT_MAX_HITS: int = 6
## Bäume (Nutzervorgabe 2026-12-12): ein Volltreffer (Stamm ≤ FLAK_BOLT_HIT_RADIUS
## neben der Bahn) kostet den Baum eine Wachstumsstufe ohne Holz, auf der letzten
## Stufe wird er gefällt; jeder getroffene Baum zählt gegen FLAK_BOLT_MAX_HITS.
## Getroffen wird bis zur Baumkrone: Höhe = Modellmaßstab × diesem Wert (Tanne bei
## TREE_FULL_SCALE 2,0 → 4,4 m), mindestens das Brustband der Einheiten.
const FLAK_BOLT_TREE_HEIGHT_PER_SCALE: float = 2.2
## Volltreffer: Einheitenmitte höchstens so weit (flach) neben der Flugbahn —
## Schaden, Trefferreaktion, zählt gegen FLAK_BOLT_MAX_HITS.
## 0,3 -> 0,4 (Nutzervorgabe 2026-12-12, größeres Projektil) -> 0,5 (Nutzervorgabe
## 2026-12-12 abends, mit den größeren Einheiten von 1,65 m und dem 15 % größeren Bolzen).
const FLAK_BOLT_HIT_RADIUS: float = 0.5
## Streifschaden bis hier: nur FLAK_BOLT_GRAZE_DAMAGE, keine Reaktion, zählt nicht.
## 0,5 -> 0,6 -> 0,7 (beides Nutzervorgabe 2026-12-12).
const FLAK_BOLT_GRAZE_RADIUS: float = 0.7
## Schwenkfeuer (Nutzervorgabe 2026-12-12): der Bolzen fliegt entlang der Armbrust;
## gefeuert wird, sobald diese Bahn höchstens so weit (flach) am Zielpunkt vorbeigeht —
## der Streifschussradius (Nutzervorgabe, zuerst der Volltrefferradius). Auf kurze
## Entfernung schießt er so schon früher im Schwenk, auf weite erst genauer
## ausgerichtet (14 m: ~2,5°, 5 m: ~6,9°).
const FLAK_SWING_FIRE_OFFSET: float = FLAK_BOLT_GRAZE_RADIUS
const FLAK_BOLT_GRAZE_DAMAGE: int = 10   # 3 -> 5 -> 10 (beide Nutzervorgabe 2026-12-12)
## Höhe über Grund, auf der der Bolzen fliegt (Mündung und Brusthöhe des Ziels);
## eine Einheit wird nur getroffen, wenn ihre Brust so nah an der Bahn liegt.
const FLAK_BOLT_HEIGHT: float = 0.9
const FLAK_BOLT_HIT_HEIGHT: float = 1.0
## Auf dem letzten Stück vor der Reichweitengrenze senkt sich der Bolzen in den Boden.
const FLAK_BOLT_DROP_LENGTH: float = 1.5

# Trefferreaktion — wie der Feuerkrieger-Feuerball (Fireball._impact: Schubser
# mit Stapelzähler, Umwerfen, Uppercut, Lenken/Beschleunigen einer laufenden
# Rolle, Nachbarn mitreißen), dazu eine Chance auf gar keine Reaktion und
# Zufall in den Stärken (Nutzervorgabe 2026-12-11).
# Chancen seit 2026-12-12 (Nutzervorgabe): keine 20 %, Hochschleudern 5 %, Umwerfen 25 %,
# Schubser als Rest 50 % (vorher 25 / 4 / 15 / 56); rollt das Ziel schon: Hochschleudern
# 10 %, Rollen 55 %, Schubser als Rest 15 % (vorher 8 / 50 / 17).
const FLAK_BOLT_NO_REACTION_CHANCE: float = 0.20
const FLAK_BOLT_ROLL_CHANCE: float = 0.25
const FLAK_BOLT_LIFT_CHANCE: float = 0.05
const FLAK_BOLT_ROLL_CHANCE_ROLLING: float = 0.55
const FLAK_BOLT_LIFT_CHANCE_ROLLING: float = 0.10
## Schubser: Feuerball-Schubser (Unit.apply_knockback) mal Zufallsfaktor.
const FLAK_BOLT_SHOVE_SCALE_MIN: float = 0.7
const FLAK_BOLT_SHOVE_SCALE_MAX: float = 1.4
const FLAK_BOLT_ROLL_DURATION_MIN: float = 0.35
const FLAK_BOLT_ROLL_DURATION_MAX: float = 0.65
const FLAK_BOLT_ROLL_BOOST_GAIN_MIN: float = 1.5
const FLAK_BOLT_ROLL_BOOST_GAIN_MAX: float = 2.5
## Gleicher Deckel wie beim Feuerball (siehe FW_FIREBALL_ROLL_BOOST_MAX).
const FLAK_BOLT_ROLL_BOOST_MAX: float = 12.0
## Uppercut: Feuerkrieger-Werte mal Zufallsfaktor.
const FLAK_BOLT_LIFT_SCALE_MIN: float = 0.8
const FLAK_BOLT_LIFT_SCALE_MAX: float = 1.2

# --- Luftschiff ---
const AIRSHIP_SPEED: float = 5.0
const AIRSHIP_MAX_CREW: int = 6
const AIRSHIP_MIN_MOVE_CREW: int = 1
## Horizontaler Abstand zum Bodenschatten, ab dem Zusteigen zählt.
const AIRSHIP_BOARD_RANGE: float = 1.5
## Reiseflughöhe über "normalem Boden" (über Wasser: über Meeresspiegel).
## Gelände zählt für das Reiseziel nur bis Kartendurchschnitt + CRUISE_CAP;
## darüber folgt das Schiff dem Terrain mit MIN_CLEARANCE Abstand.
const AIRSHIP_FLY_HEIGHT: float = 10.0
## Hartes Minimum über dem Boden direkt unter dem Rumpf (sofort erzwungen).
const AIRSHIP_MIN_CLEARANCE: float = 2.0
## Gelände über Kartendurchschnitt + Cap gilt als "hoch" (kein +10-Ziel mehr).
const AIRSHIP_CRUISE_TERRAIN_CAP: float = 5.0
## Steig-/Sinkgeschwindigkeit (m/s) Richtung Zielhöhe (weiche Übergänge).
const AIRSHIP_VERTICAL_RATE: float = 3.0
## Kleine Kollisions-/Separationsdistanz zwischen Luftschiffen (kein 100%-Stack;
## kleiner als Bodenfahrzeuge ~3,0). Luftschiffe separieren nur gegeneinander.
const AIRSHIP_SEPARATION: float = 2.0
## Push-Tempo-Faktor: Luftschiffe schieben sich viel schneller frei als Bodeneinheiten.
const AIRSHIP_SEPARATION_SPEED_MULT: float = 4.0
## Kollisionsabstand der Bodenfahrzeuge (Mittenabstand, bei dem sich zwei
## Fahrzeuge berühren; Fußeinheiten weichen ab der Hälfte aus). Nutzervorgabe
## 2026-12-12: Bolzenwerfer 3,0 -> 2,0, Feuerramme 3,0 -> 2,5, Katapult 3,2 -> 2,8.
const SIEGE_SEPARATION: float = 2.8
const FLAK_SEPARATION: float = 2.0
const FIRERAM_SEPARATION: float = 2.5
## Formations-Spreizung für Luftschiffe: skaliert die (engen) Member-/Gruppen-
## Offsets, sodass die Zielpunkte mehrerer Luftschiffe außerhalb der
## Separationsblase (~2 m) liegen und leicht erreichbar sind (0,55 m × 5 ≈ 2,75 m).
const AIRSHIP_FORMATION_SCALE: float = 5.0
## Formations-Spreizung für Bodenfahrzeuge (Katapult/Feuerramme): ihre
## Separationsblase (~3,0–3,2 m) ist größer als beim Luftschiff, daher ein
## größerer Faktor, damit die Zielpunkte mehrerer Fahrzeuge außerhalb der Blase
## liegen (0,55 m × 7,5 ≈ 4,0 m > 3,2 m) — sonst drängen sie sich am Ziel.
const VEHICLE_FORMATION_SCALE: float = 7.5
## Reichweiten-Bonus für Fernkampf/Bekehrung/Zauber von Bord (nur im Stand).
const AIRSHIP_RANGE_BONUS: float = 3.0
## Hüllentreffer (Feuerball-Zauber-Bolts + Katapult-Lufttreffer) bis zur Explosion.
const AIRSHIP_HULL_HITS: int = 2
## Explosionsschaden an allen Insassen; der anschließende Sturz aus Flughöhe
## nutzt den normalen Wurf-Pfad (Wasser = Ertrinken).
const AIRSHIP_CRASH_DAMAGE: int = 30
## Leere Luftschiffe treiben langsam Richtung erreichbarem Terrain.
const AIRSHIP_DRIFT_SPEED: float = 0.5
## Maximaler Abstand zum Absetzpunkt beim "Absetzen an..."-Befehl.
const AIRSHIP_UNLOAD_RANGE: float = 2.0
## Feuerkrieger-Schadensfaktor gegen Ziele in der Luft (Deck-Crew UND
## hochgeschleuderte Einheiten — `Unit.is_airborne()`). Phase 10c trimmte den
## Verdoppler auf +20 %, weil die Kombo „hochwerfen und abschießen" mit dem Lift
## zuverlässig wurde; 2026-09-02 auf **+10 %** halbiert (Nutzerentscheidung, im
## selben Zug mit dem stärkeren Flächenschaden).
const FIREWARRIOR_AIRBORNE_MULT: float = 1.1

# =============================================================================
# NAHKAMPF ALLGEMEIN (alle Einheiten)
# =============================================================================

const MELEE_RANGE: float = 1.2
## Standard-Aggro-Radius von Nahkämpfern (Krieger etc.).
const MELEE_AGGRO_RADIUS: float = 8.0
## Sekunden zwischen zwei Schlägen.
const ATTACK_COOLDOWN: float = 0.8
## Basis-Schadenswerte der drei Schlagarten (x melee_strength der Einheit).
const MELEE_PUNCH: int = 6
const MELEE_KICK: int = 8
const MELEE_SHOVE: int = 3
## Wahrscheinlichkeiten für Kick/Schubser (Rest = Punch).
const KICK_CHANCE: float = 0.2
const SHOVE_CHANCE: float = 0.15
## Selbstheilung: Verzögerung nach dem letzten Kampf und HP/s danach.
const REGEN_DELAY: float = 8.0
const REGEN_RATE: float = 5.0

# =============================================================================
# LEICHEN
# =============================================================================

## Liegezeit der Leiche, danach versinkt sie im Boden.
const CORPSE_DURATION: float = 6.0
## Dauer der Versink-Animation. ACHTUNG: verlängert die Gesamt-Lebenszeit von
## Leichen in der Welt — der Zentroid-Drift-Test (test_combat_groups) misst
## über alle Einheiten inkl. Leichen und reagiert auf große Änderungen.
const CORPSE_SINK_DURATION: float = 1.0
## Wie tief das Leichen-Sprite versinkt (Sprite-Höhe + Rand).
const CORPSE_SINK_DEPTH: float = 1.6
## Anteil der Einheiten, die in den liegenden Posen (Leiche, Flug) auf dem
## BAUCH statt auf dem Rücken landen. Einmal je Einheit gewürfelt, damit nicht
## jede Leiche gleich herum liegt. 0 = alle auf dem Rücken, 1 = alle auf dem
## Bauch.
const LIE_FACE_DOWN_CHANCE: float = 0.4

# =============================================================================
# ERTRINKEN (Phase 10a)
# =============================================================================
# Eine ins Wasser gerollte/geschleuderte Einheit stirbt sofort, zappelt aber
# noch kurz an der Oberfläche und versinkt dann unter der (undurchsichtigen)
# Wasserfläche. Zusammen deutlich kürzer als eine Leiche an Land — im Wasser
# soll nichts treiben.

## Zappeldauer an der Oberfläche (Drown-Animation).
const DROWN_FLAIL_DURATION: float = 0.7
## Absinkdauer danach; anschließend ist die Leiche verschwunden.
const DROWN_SINK_DURATION: float = 1.1
## Wie tief die Figur beim Zappeln schon im Wasser steht (m unter SEA_LEVEL).
const DROWN_FLOAT_DEPTH: float = 0.9
## Absinktiefe (m) — Sprite-Höhe plus Reserve gegen den Tiefen-Bias des
## Billboard-Shaders, damit am Ende nichts mehr durch die Wasserfläche lugt.
const DROWN_SINK_DEPTH: float = 1.9
## Wasser ist allein über die Höhe definiert — es gibt keine modellierte Tiefe,
## alles Wasser ist gleich "tief". Der Uferzug ist deshalb eine rein waagerechte
## Frage: so weit muss der Körper HINTER der Wasserlinie liegen, damit er im
## Wasser und nicht auf der Kante versinkt.
const DROWN_SHORE_MARGIN: float = 0.9
## Obergrenze des Uferzugs (m). Wer weiter draußen ertrinkt, wird gar nicht
## gezogen; wer nichts Passendes in Reichweite hat, bleibt ebenfalls liegen.
const DROWN_DRAG_MAX: float = 2.5
## Tempo (m/s) des Uferzugs.
const DROWN_DRAG_SPEED: float = 2.5

# =============================================================================
# ROLLEN (Statuseffekt — Schubser, Wurf-Landungen, Stolpern)
# =============================================================================

## Bodengeschwindigkeit beim Rollen (Hangneigung addiert etwas Tempo).
const ROLL_SPEED: float = 5.5
## Dauer eines Mini-Rollers auf flachem Boden (Schubser / Feuerball-Umwerfer).
const MINI_ROLL_DURATION: float = 0.35
## Noch kürzerer Purzler für angrenzende, vom Feuerball umgeworfene Einheiten.
const NEIGHBOR_ROLL_DURATION: float = 0.25
## Rollschaden (HP/s); tödlicher Schaden wird bis zum Roll-Ende aufgeschoben.
const ROLL_DPS: float = 5.0
## Chance, dass ein Schubser das Ziel umwirft (Mini-Roller, auch auf flachem Boden).
const SHOVE_ROLL_CHANCE: float = 0.25
## Chance/s, beim Hinablaufen sehr steiler Hänge von selbst ins Stolpern zu geraten.
const STEEP_ROLL_CHANCE_PER_SEC: float = 0.5

# =============================================================================
# RÜCKSTOSS & ANHEBEN (Phase 10c — Unit.apply_lift)
# =============================================================================

## Feuerball-Zauber: Schubradius etwas GRÖSSER als der Schadensradius — Randtreffer werden
## nur geschoben, nicht verletzt. 3,2 -> 3,5 (Nutzervorgabe 2026-12-11). Der Feuerregen hat
## seit 2026-12-11 eigene Radien (FIRESTORM_*_RADIUS) und blieb bei 0,8 / 2,5 / 3,2.
const FIREBALL_PUSH_RADIUS: float = 3.5
const FIREBALL_PUSH_SPEED: float = 5.0
const FIREBALL_LIFT_SPEED: float = 6.5
## Blitz: stärker als der Feuerball.
const LIGHTNING_PUSH_RADIUS: float = 2.6
const LIGHTNING_PUSH_SPEED: float = 7.0
const LIGHTNING_LIFT_SPEED: float = 9.0
## Feuerkrieger-Feuerball: welche der DREI exklusiven Wirkungen ein Treffer am
## Hauptziel hat (Anheben > Umwerfen > Stossen, siehe Fireball.impact_outcome).
## Die _ROLLING-Werte gelten fuer ein Ziel, das bereits rollt.
##
## 2026-09-02 (Nutzerentscheidung): gegen ROLLENDE Ziele wurde das Umwerfen
## deutlich staerker (0,30 -> 0,50) und das Anheben schwaecher (0,10 -> 0,08) —
## ein Koerper am Boden wird eher weitergerollt als hochgerissen.
const FW_FIREBALL_ROLL_CHANCE: float = 0.06
const FW_FIREBALL_LIFT_CHANCE: float = 0.04
const FW_FIREBALL_ROLL_CHANCE_ROLLING: float = 0.50
const FW_FIREBALL_LIFT_CHANCE_ROLLING: float = 0.08
## Ein Lift ERSETZT den Bodenschub: weniger Horizontale, kleiner Hüpfer.
const FW_FIREBALL_LIFT_PUSH: float = 1.2
const FW_FIREBALL_LIFT_UP: float = 3.0
## Kämpft die FEINDLICHE Schamanin so nah an einem Prediger, bricht seine Predigt
## ab und er kann keine neue beginnen (Original-Populous-Regel, Phase 10i Teil 2).
## Gegenmittel gegen die im Balance-Labor belegte Prediger-Dominanz: 20 Prediger
## bekehren 20 zeitgleich ausgebildete Krieger verlustfrei (0:3 Siege, 19,7
## Bekehrte). Ohne kämpfende Schamanin bleibt diese Dominanz unangetastet — die
## Regel ist ein Gegenmittel, keine Nerfung.
const PREACHER_SHAMAN_DISTURB_RANGE: float = 6.0

## Anhebe-Chance bei fast totem Ziel als Vielfaches der Basis (1.0 = keine
## Skalierung), linear invers über die HP: je verletzter das Ziel, desto leichter
## fliegt es. Bei 2.0 also 4 % bei voller Gesundheit und **8 %** kurz vor dem Tod
## (rollendes Ziel 8 % → **16 %**). 2026-09-02 von 3.0 gesenkt
## (Nutzerentscheidung, im Zug mit dem staerkeren Umwerfen).
const FW_FIREBALL_LIFT_HP_MAX_MULT: float = 2.0
## Flächenschaden des Feuerkrieger-Feuerballs (Phase 10i Teil 3): Radius und
## Anteil am Hauptzielschaden. Trifft NUR Feinde und macht keinen Rückstoß —
## Feuerkrieger schießen in Massen, mit Friendly Fire würde die hintere Reihe die
## eigene Front zerlegen. Grund: sie teilen im Balance-Labor 100 % des
## Kriegerpools aus und töten trotzdem fast niemanden — ein Konzentrations-,
## kein Schadensproblem.
##
## Der Radius ist an der **Einheitengeometrie** ausgerichtet (Nutzerentscheidung
## 2026-08-05, in zwei Schritten von 2,0 m / 50 % auf 1,2 m / 20 %): ein 6er-Pack
## ist maximal 1,10 m breit (`TribeCommands.MEMBER_OFFSETS`) und eine
## Nahkampfgruppe 0,9 m (`Unit.MELEE_SLOT_RADIUS`), 1,2 m fasst also **genau einen
## Pack** — und lässt die Nachbargruppe (2,2 m Zentrumsabstand, `GROUP_SPACING`)
## sowie den nächsten Angreifer des Nachbarkampfs (2,8 − 0,9 = 1,9 m) draußen. Bei
## 2,0 m griff der Splash in die Nachbarschaft über und drehte im Labor die Paarung
## Luftschiff gegen Feuerkrieger. Achtung: die Radiusabfrage misst **flach in
## XZ**, der Bereich ist also ein senkrechter Zylinder — ein Bodeneinschlag
## trifft auch Fliegende darüber.
##
## **Die Wirkung skaliert mit der DICHTE, nicht mit der Truppenzahl** (gemessen
## 2026-08-05, `feuerkrieger_vs_krieger_200_anmarsch`): bei 20 gegen 20 stehen
## vier lose 6er-Packs, der Radius findet meist niemanden; in einem 200er-Klumpen
## liegen bei `UnitManager.SEPARATION_RADIUS` 0,44 m fast immer ~3 weitere Ziele
## drin, und der Splash **verdoppelt** den Schadensdurchsatz. Feuerkrieger sind
## damit bewusst eine **Masseneinheit** (Nutzerentscheidung: so gewollt, kein
## Opferdeckel je Ball). Wer die kleinen Gefechte beurteilt, unterschätzt diese
## Konstanten um etwa eine Größenordnung.
const FW_FIREBALL_BLAST_RADIUS: float = 1.3
const FW_FIREBALL_BLAST_FRAC: float = 0.3
## Rolldauer, die EIN Feuerball dem Ziel aufdrueckt. Trifft es ein bereits
## rollendes Ziel, verlaengert start_roll den Sturz um diese Zeit ab dem Treffer
## (Nutzerentscheidung 2026-09-02: 0,5 s statt der allgemeinen 0,35 s aus
## MINI_ROLL_DURATION — der Feuerball haelt ein Ziel damit sichtbar am Boden).
## Bewusst ein EIGENER Wert: MINI_ROLL_DURATION haengt an Wurflandungen,
## Klippenstuerzen, Nahkampf-Schubsern und Gebaeudetruemmern.
const FW_FIREBALL_ROLL_DURATION: float = 0.5
## Ein Treffer auf ein BEREITS rollendes Ziel stoesst es nicht mehr (der 0,35-m-
## Schubser war neben den ~2,75 m Rollstrecke bedeutungslos), sondern **lenkt**
## die Rolle und **beschleunigt** sie: je Treffer +GAIN auf die aktuelle
## Rollgeschwindigkeit, gedeckelt bei MAX (Nutzerentscheidung 2026-09-02:
## aufstapeln, nicht nur auffuellen).
##
## Der Deckel ist PFLICHT, nicht Kosmetik: `_tick_roll` uebergibt die
## Rollgeschwindigkeit am Scheibenrand direkt an `throw_airborne` und traegt sie
## in Klippenstuerze — ohne Deckel schiesst eine 200er-Feuerlinie Koerper quer
## ueber die Karte und ins All. 12 m/s entspricht dem Tornado-Auswurf, ist also
## das schnellste, was das Spiel sonst kennt.
const FW_FIREBALL_ROLL_BOOST_GAIN: float = 2.0
const FW_FIREBALL_ROLL_BOOST_MAX: float = 12.0
## Ein FRISCHES Umwerfen reisst Nachbarn mit: Radius um das Ziel und Chance je
## Nachbar (die dann NEIGHBOR_ROLL_DURATION rollen). Radius 2026-09-02 von 0,9
## auf 1,0 m erhoeht; standen vorher als lokale Konstanten in fireball.gd und
## damit ausserhalb dieser Datei — jetzt hier, wo die Feuerballwerte leben.
const FW_FIREBALL_NEIGHBOR_ROLL_RADIUS: float = 1.0
const FW_FIREBALL_NEIGHBOR_ROLL_CHANCE: float = 0.5
## Treffer auf bereits fliegende Ziele: der Lift wird IMMER verstärkt.
const LIFT_AIRBORNE_BONUS: float = 2.0
const LIFT_AIRBORNE_PUSH_FACTOR: float = 0.5
## Obergrenze der Flughöhe (m über dem Boden darunter) für JEDEN Wurf. Ohne
## sie stapeln sich Feuerball-Kombos zu Würfen aus dem Bild heraus. Es wird
## nur der AUFSTIEG gekappt — wer weiter oben startet (vom Zeppelindeck
## geschleudert), fällt von dort, statt nach unten versetzt zu werden.
const LIFT_MAX_HEIGHT: float = 8.0
## Was vom Hochschub nicht mehr unter den Deckel passt, wird stattdessen mit
## diesem Faktor auf den SEITLICHEN Schub gelegt (1,0 = eins zu eins).
const LIFT_SIDEWAYS_TRANSFER: float = 1.0
# --- Scheibenwelt: Sturz ins All (Phase 10j) ---
# Die unsichtbare Mauer an der Weltgrenze (WORLD_EDGE_MARGIN /
# WORLD_BOUNCE_RESTITUTION, Phase 10c) ist ENTFALLEN. Sie war die Behandlung eines
# Symptoms: die Schamanin landete ausserhalb der Karte, weil
# TerrainData.get_height() seine Eingaben clampt und draussen die Randhoehe
# fortsetzt — es gab also UEBERALL Boden. Seit 10j ist draussen der Void, und wer
# hinausgeschleudert wird, faellt.
## Tiefe unter dem Absprungpunkt, ab der eine ins All gestuerzte Einheit entsorgt
## wird (sie ist da langst ausser Sicht). Bei THROW_GRAVITY 18 sind das ~3,7 s
## freier Fall.
const VOID_FALL_DEPTH: float = 120.0
## Notausgang, falls ein Sturz ohne Vertikalgeschwindigkeit beginnt und die
## Tiefenschwelle nie erreicht.
const VOID_FALL_MAX_TIME: float = 15.0
## Gesamttiefe der Scheibe unter dem Meeresspiegel: kurze senkrechte Felskante am
## Rand, darunter ein umgedrehter Kegel mit abgerundeter Spitze (Nutzerentscheidung
## 2026-08-05, TerrainRim). Ohne diesen Koerper waere die Scheibe papierduenn und
## man sehe bei flachem Kamerawinkel hindurch.
const WORLD_RIM_SKIRT_DEPTH: float = 60.0
## Hoehe des Wasserfall-Bands unter dem Meeresspiegel. BEWUSST kuerzer als die
## Scheibe tief ist: das Wasser stuerzt senkrecht in den Abgrund, waehrend sich der
## Kegel nach innen verjuengt, und loest sich per Alpha-Gradient auf, bevor es die
## Spitze erreicht (Nutzervorgabe). Genau dieser Kontrast macht die Kegelform lesbar.
const WATERFALL_HEIGHT: float = 34.0
const WATERFALL_SCROLL_SPEED: float = 1.6

# =============================================================================
# BRAND / LAVA (Einheiten)
# =============================================================================

const LAVA_CONTACT_DAMAGE: int = 20
## Kontakt mit fluessiger Lava (Nutzervorgabe 2026-12-22): ein Treffer je LAVA_DAMAGE_INTERVAL Sekunden,
## solange der Kontakt dauert, ohne Obergrenze — LAVA_CONTACT_DAMAGE, Golems LAVA_GOLEM_CONTACT_DAMAGE
## (auch gehaertete). Solange ruht der Brand; danach brennt die Einheit BURN_DURATION weiter.
## Fahrzeuge: hoechstens ein Treffer je Intervall (und wie bisher einer je Lavaquelle).
const LAVA_GOLEM_CONTACT_DAMAGE: int = 40
const LAVA_DAMAGE_INTERVAL: float = 1.0
## So lange nach der letzten Kontaktpruefung gilt der Kontakt noch (laenger als LAVA_CONTACT_INTERVAL).
const LAVA_TOUCH_GRACE: float = 0.4
const BURN_DURATION: float = 4.0
## Gesamtschaden über die Brenndauer.
const BURN_TOTAL_DAMAGE: int = 60
## Gebäude in Lavakontakt: 1 Zerstörungsstufe je VOLLE Kontaktsekunden …
const LAVA_BUILDING_STAGE_TIME: float = 5.0
## … wobei der Kontaktzähler resettet, wenn so lange keine Lava anliegt.
const LAVA_BUILDING_CONTACT_GRACE: float = 1.0

# --- LAVA: Fluss, Lebensdauer, Kostendeckel (Phase 10c) ---
## Lebensdauer JEDER Lava-Instanz nach dem Spawn (Vulkan, Erdbeben, …).
const LAVA_LIFETIME: float = 5.0
## Katapult-Pfütze: eigener Wert, Verhalten sonst identisch.
const LAVA_CATAPULT_LIFETIME: float = 5.0
## Zähflüssig: Grundtempo der Front (m/s) — vorher 3,0-3,2.
const LAVA_FLOW_SPEED: float = 0.9
## Hangabhängigkeit: Tempo = FLOW_SPEED * (1 + BIAS * Gefälle), bergauf 0.
const LAVA_SLOPE_BIAS: float = 2.5
## Unter diesem Gefälle staut sich die Lava zur Pfütze.
const LAVA_MIN_SLOPE: float = 0.04
## Glühdauer einer frisch überströmten Stelle (Schadensfenster).
const LAVA_MOLTEN_TIME: float = 3.0
## Kostendeckel: Kontaktprüfung und Mesh-Neubau (Sekunden).
const LAVA_CONTACT_INTERVAL: float = 0.25
const LAVA_VISUAL_INTERVAL: float = 0.2

# --- LAVA: Wegfindung meidet flüssige Lava (Nutzervorgabe 2026-12-07) ---
## Felder unter flüssiger Lava bleiben begehbar, kosten im A* aber das Vielfache:
## ein Umweg bis (Faktor - 1) m je Meter Lava wird vorgezogen; ohne anderen Weg
## laufen Einheiten notfalls doch hindurch.
const LAVA_PATH_WEIGHT: float = 20.0
## Sicherheitsrand um die brennende Fläche (m), gemessen bis zur Feldmitte.
const LAVA_PATH_MARGIN: float = 0.7
## So weit (m) schaut eine laufende Einheit voraus, ob neue Lava auf ihrem Weg liegt.
const LAVA_AVOID_LOOKAHEAD: float = 8.0
## Nach einem Umplanen frühestens wieder nach so vielen erreichten Wegpunkten
## (Kostendeckel, wenn es keinen Weg außen herum gibt).
const LAVA_REPLAN_WAYPOINTS: int = 3

# --- VERBRANNTER BODEN (Nutzervorgabe 2026-12-10) ---
## Alles, worüber Lava läuft, ist verbrannt (TerrainData.scorch): dort wächst
## nichts und es kann nicht gebaut werden; stehende Gebäude bleiben unberührt.
## Sekunden, bis verbrannter Boden ohne neue Lava wieder ganz normal ist.
const SCORCH_RECOVER_TIME: float = 180.0
## Ab diesem Brandwert (0..1) gilt ein Feld als verbrannt. Darunter ist der Boden
## schon fast wieder der alte — bei 0,35 sind das die letzten 63 s der Erholung.
const SCORCH_BLOCK_LEVEL: float = 0.35

# =============================================================================
# ZAUBER — Ladungen (charge_cost = Mana pro Ladung) und Reichweite
# =============================================================================

const SPELL_FIREBALL_CHARGE_COST: float = 30.0   # 30 -> 25 (Nutzervorgabe 2026-12-11) -> 30 (2026-12-29)
const SPELL_FIREBALL_MAX_CHARGES: int = 4
## 8 -> 9 m (Nutzervorgabe 2026-09-07: KEIN Zauber unter 9 m Reichweite — der
## Feuerball war der einzige, der die Schamanin naeher heranzwang).
const SPELL_FIREBALL_CAST_RANGE: float = 10.0   # 9 -> 10 (Nutzervorgabe 2026-12-11)

const SPELL_LIGHTNING_CHARGE_COST: float = 200.0
const SPELL_LIGHTNING_MAX_CHARGES: int = 4
const SPELL_LIGHTNING_CAST_RANGE: float = 13.0   # 12 -> 13 (Nutzervorgabe 2026-12-11)

const SPELL_SWARM_CHARGE_COST: float = 90.0   # 100 -> 90 (Nutzervorgabe 2026-12-11)
const SPELL_SWARM_MAX_CHARGES: int = 4
const SPELL_SWARM_CAST_RANGE: float = 10.0

const SPELL_LANDBRIDGE_CHARGE_COST: float = 140.0   # 150 -> 140 (Nutzervorgabe 2026-12-11)
const SPELL_LANDBRIDGE_MAX_CHARGES: int = 4
const SPELL_LANDBRIDGE_CAST_RANGE: float = 10.0   # 9 -> 10 (Nutzervorgabe 2026-12-11)

const SPELL_TORNADO_CHARGE_COST: float = 220.0
const SPELL_TORNADO_MAX_CHARGES: int = 3
const SPELL_TORNADO_CAST_RANGE: float = 11.0

const SPELL_SUPERTORNADO_CHARGE_COST: float = 900.0   # 1200 -> 1100 (Nutzervorgabe 2026-12-11) -> 900 (2026-12-29)
const SPELL_SUPERTORNADO_MAX_CHARGES: int = 1
const SPELL_SUPERTORNADO_CAST_RANGE: float = 12.0

const SPELL_EARTHQUAKE_CHARGE_COST: float = 360.0   # 400 -> 360 (Nutzervorgabe 2026-12-11)
const SPELL_EARTHQUAKE_MAX_CHARGES: int = 2
const SPELL_EARTHQUAKE_CAST_RANGE: float = 12.0   # 11 -> 12 (Nutzervorgabe 2026-12-11)

const SPELL_VOLCANO_CHARGE_COST: float = 1400.0   # 1600 -> 1500 (Nutzervorgabe 2026-12-11) -> 1400 (2026-12-29)
const SPELL_VOLCANO_MAX_CHARGES: int = 1
const SPELL_VOLCANO_CAST_RANGE: float = 12.0

const SPELL_FIRESTORM_CHARGE_COST: float = 700.0   # 775 -> 700 (Nutzervorgabe 2026-12-29)
const SPELL_FIRESTORM_MAX_CHARGES: int = 2
const SPELL_FIRESTORM_CAST_RANGE: float = 12.0

const SPELL_FLATTEN_CHARGE_COST: float = 200.0   # 300 -> 280 (Nutzervorgabe 2026-12-11) -> 200 (2026-12-29)
const SPELL_FLATTEN_MAX_CHARGES: int = 3
const SPELL_FLATTEN_CAST_RANGE: float = 10.0

const SPELL_SINK_CHARGE_COST: float = 320.0   # 350 -> 320 (Nutzervorgabe 2026-12-11)
const SPELL_SINK_MAX_CHARGES: int = 3
const SPELL_SINK_CAST_RANGE: float = 11.0   # 10 -> 11 (Nutzervorgabe 2026-12-11)

## --- Hypnose (Zauber 12, Phase 10k) ---
## Bekehrt gegnerische Anhänger in einem kleinen Quadrat VORÜBERGEHEND zum
## eigenen Stamm; sie sind so lange normal steuerbar. Die Schamanin ist immun,
## Prediger sind es NICHT (anders als bei der Bekehrung).
const SPELL_HYPNOSIS_CHARGE_COST: float = 240.0   # 210 -> 220 (Nutzervorgabe 2026-12-11) -> 240 (2026-12-22)
const SPELL_HYPNOSIS_MAX_CHARGES: int = 2   # 3 bis 2026-12-22 (Nutzervorgabe)
const SPELL_HYPNOSIS_CAST_RANGE: float = 10.0
## Kantenlänge des Wirkquadrats (m) und Dauer des Kontrollwechsels (s).
const HYPNOSIS_AREA_SIZE: float = 4.0
const HYPNOSIS_DURATION: float = 30.0

## --- Golem beschwören (Zauber 13, 2026-09-06) ---
## Beschwoert am Zielpunkt einen Golem (Werte GOLEM_* oben). Zwischen Feuerregen
## (775) und Supertornado (1100): 400 LP und drei Minuten Lebenszeit sind stark,
## aber der Golem ist beschiessbar und zeitlich begrenzt (Nutzerentscheidung).
const SPELL_GOLEM_CHARGE_COST: float = 800.0   # 900 -> 800 (Nutzervorgabe 2026-11-18), am 2026-12-11 kurz 850, dann wieder 800
## 2 -> 1 fuer alle vier Golemzauber (Nutzervorgabe 2026-12-20); seitdem laden sie nur mit fertiger
## Ritualkammer (Tribe.SPELL_PREREQUISITES).
const SPELL_GOLEM_MAX_CHARGES: int = 1
const SPELL_GOLEM_CAST_RANGE: float = 10.0
## Zauber 14 "Daemonengolem beschwoeren" (2026-11-16): Ladungen und Reichweite wie
## der Golem, die Ladung kostet ein Drittel weniger (Nutzervorgabe 2026-11-16:
## 900 -> 600). Vorerst nur beim menschlichen Spieler in der Leiste
## (Spell.create_player_set), Taste C. Seit der Golem 800 kostet (2026-11-18), blieb er fest bei 600;
## am 2026-12-11 kurz alle Golems +50, dann Golem und Daemon wieder 800 / 600 (Genesis blieb 650).
const SPELL_DEMON_GOLEM_CHARGE_COST: float = 580.0   # 600 -> 580 (Nutzervorgabe 2026-12-29)
const SPELL_DEMON_GOLEM_MAX_CHARGES: int = SPELL_GOLEM_MAX_CHARGES
const SPELL_DEMON_GOLEM_CAST_RANGE: float = SPELL_GOLEM_CAST_RANGE
## Zauber 15 "Genesisgolem beschwoeren" (Nutzervorgabe 2026-11-17): Kosten anfangs wie der
## Daemonengolem; seit 2026-12-11 eigener Wert 650 (Golem und Daemon gingen auf 800 / 600 zurueck,
## Genesis nicht). Taste Y.
const SPELL_GENESIS_GOLEM_CHARGE_COST: float = 720.0   # 650 -> 720 (Nutzervorgabe 2026-12-29)
const SPELL_GENESIS_GOLEM_MAX_CHARGES: int = SPELL_DEMON_GOLEM_MAX_CHARGES
const SPELL_GENESIS_GOLEM_CAST_RANGE: float = SPELL_DEMON_GOLEM_CAST_RANGE
## Zauber 17 "Engelsgolemin beschwoeren" (Nutzervorgabe 2026-12-19): vorerst Kosten, Ladungen und Reichweite
## wie die Golemin (Vorschlag fuer spaeter: 1000 Mana). Taste M.
const SPELL_ANGEL_GOLEM_CHARGE_COST: float = 1000.0   # Nutzervorgabe 2026-12-21 (vorher wie die Golemin 800)
const SPELL_ANGEL_GOLEM_MAX_CHARGES: int = SPELL_GOLEM_MAX_CHARGES
const SPELL_ANGEL_GOLEM_CAST_RANGE: float = SPELL_GOLEM_CAST_RANGE
## Zauber 18 "Goettervision" (Nutzervorgabe 2026-12-22): deckt am Zielpunkt GOD_VISION_SECONDS
## lang einen Kreis von GOD_VISION_RADIUS auf, als stuende dort eine eigene Einheit
## (FogOfWar.add_eye). 2 Ladungen, 300 Mana fuer 20 s (Nutzervorgabe 2026-12-29,
## vorher 450 fuer 10 s), Reichweite unbegrenzt: die Schamanin zaubert, wo sie steht. Laedt nur mit
## einem fertigen verstaerkten Wachturm (Tribe.SPELL_PREREQUISITES). Taste O.
const SPELL_GOD_VISION_CHARGE_COST: float = 300.0   # 450 until 2026-12-29 (user spec)
const SPELL_GOD_VISION_MAX_CHARGES: int = 2
const SPELL_GOD_VISION_CAST_RANGE: float = INF
const GOD_VISION_RADIUS: float = 20.0
const GOD_VISION_SECONDS: float = 20.0   # 10 until 2026-12-29 (user spec)
## Zauber 19 "Stampede" (Nutzervorgabe 2026-12-21/22): am Zielpunkt erscheinen STAMPEDE_ANIMALS
## Plagetiere (PLAGUE_*), zur Haelfte Affen, zur Haelfte Rehe, verteilt auf STAMPEDE_RADIUS.
## 4 Ladungen, 170 Mana (Nutzervorgabe 2026-12-22; vorher 3 und 150, anfangs 200), laedt seit 2026-12-29 nur mit fertiger Foersterei. Seit 2026-12-22 16 statt 20 Tiere auf 15 statt
## 6 m, in Gruppen verstreut; jedes laeuft gleich zum naechsten Baum. Die KI setzt sie noch nicht ein. Taste U.
const SPELL_STAMPEDE_CHARGE_COST: float = 170.0
const SPELL_STAMPEDE_MAX_CHARGES: int = 4
const SPELL_STAMPEDE_CAST_RANGE: float = 11.0
const STAMPEDE_ANIMALS: int = 16
const STAMPEDE_RADIUS: float = 15.0
## Zauber 16 "Baumwachstum" (Nutzervorgabe 2026-12-06): anfangs 15 % billiger als der
## Tornado (220 -> 187), 2026-12-11 fest 170, 2026-12-22 210, seit 2026-12-29 180 (Nutzervorgaben), 3 Ladungen. Die KI nutzt ihn
## seit 2026-12-06 (AI_TREE_GROWTH_*).
const SPELL_TREE_GROWTH_CHARGE_COST: float = 180.0
const SPELL_TREE_GROWTH_MAX_CHARGES: int = 3
const SPELL_TREE_GROWTH_CAST_RANGE: float = 12.0   # 10 until 2026-12-29 (user spec)
## Wirkkreis 12 m Durchmesser, 60 s; Baeume darin wachsen und vermehren sich
## FACTOR-mal so schnell (Nutzervorgabe 2026-12-29; vorher 10 m und x4, bis 2026-12-22 8 m
## und x2). Ueberlappende Kreise multiplizieren sich (x3, x9, x27),
## jeder behaelt seine eigene Laufzeit (TreeManager.growth_zones).
const TREE_GROWTH_SPELL_RADIUS: float = 6.0
const TREE_GROWTH_SPELL_DURATION: float = 60.0
const TREE_GROWTH_SPELL_FACTOR: float = 3.0
## KI (Nutzervorgabe 2026-12-06: "KI soll den Spell auch nutzen"): jede Persoenlichkeit
## haelt eine Ladung vorraetig (AIPersonality.spell_reserve). Gewirkt wird nur ohne Gegner
## in Zauberreichweite und mit der Schamanin daheim, alle AI_TREE_GROWTH_TICK_INTERVAL
## KI-Ticks (1 s) geprueft, auf den Punkt im Umkreis AI_TREE_GROWTH_SEARCH_RADIUS um die
## Basis mit der hoechsten Punktzahl im Kreis (TreeManager.growth_spell_spot): wachsender
## Baum 1 Punkt, ausgewachsener AI_TREE_GROWTH_GROWN_WEIGHT (er sprosst nur schneller);
## mindestens AI_TREE_GROWTH_MIN_SCORE, nie in einen schon laufenden Kreis. Gemessen in
## einer KI-Partie: wegen des Baumabstands (2 Zellen) stehen selten mehr als 3 wachsende
## Baeume in einem Kreis von 4 m Radius (seit 2026-12-22 5 m, seit 2026-12-29 6 m) — "mindestens 4 wachsende" kam fast nie vor.
const AI_TREE_GROWTH_TICK_INTERVAL: int = 5
const AI_TREE_GROWTH_SEARCH_RADIUS: float = 30.0
const AI_TREE_GROWTH_MIN_SCORE: float = 3.0
const AI_TREE_GROWTH_GROWN_WEIGHT: float = 0.5
## Baumwachstum als Holzquelle (2026-12-29, AIPersonality.tree_growth_stack): Kreise auf DERSELBEN
## Stelle multiplizieren sich, einzelne bringen fast nichts. Gemessen mit einem Faelltrupp von 6
## Braves in 80 s (insel, plateau, seenland, je 5 Seeds), Holz mehr als derselbe Trupp ohne Zauber:
## 1 Ladung +1, 2 +4, 3 +11 (mit x4, 5 m und 210 Mana etwa +1, +5, +20). Der Trupp geht erst nach dem letzten Zauber los, sonst
## ist der Hain schon kahl.
const AI_TREE_GROWTH_STACK: int = 3

# =============================================================================
# ZAUBER — Effektwerte
# =============================================================================

# --- Feuerball (auch je Bolt des Feuerregens) ---
## Phase 10k: 60/30 -> 20/10. Der Feuerball toetet damit keinen Braves mehr
## direkt (60 war genau ein Brave-Leben) — er wird von der Toetungs- zur
## Stoerwaffe: er wirbelt eine ganze Traube durch die Luft und unterbricht
## Kaempfe, Bekehrungen und Arbeit. Bei 30 Mana und 4 Ladungen der Dauerzauber.
const FIREBALL_DIRECT_DAMAGE: int = 20
const FIREBALL_SPLASH_DAMAGE: int = 15   # 10 -> 15 (Nutzervorgabe 2026-12-11)
## Wirbelhoehen in Metern (Phase 10k): der Direkttreffer fliegt hoeher als die
## Splash-Opfer. Der Sturzschaden folgt daraus ueber CLIFF_FALL_DAMAGE_PER_M —
## 4 m ergeben 24 HP, 2 m ergeben 12 HP, es gibt also kein eigenes Schadensmodell
## fuer den Wirbel. Deckel bleibt LIFT_MAX_HEIGHT.
const FIREBALL_WHIRL_DIRECT: float = 4.0
const FIREBALL_WHIRL_SPLASH: float = 2.0
## Der Feuerball verfolgt das beim Ausloesen erfasste Ziel, solange es sich nicht
## weiter als das vom eigentlichen Zielpunkt entfernt (in der 1,0-s-Zauberzeit
## laeuft eine Einheit bis zu 4 m). Darueber schlaegt er auf dem Punkt ein.
const FIREBALL_CHASE_MAX_DRIFT: float = 6.0
## Umkreis um den Zielpunkt, in dem beim Ausloesen nach einem Verfolgungsziel
## gesucht wird.
const FIREBALL_ACQUIRE_RADIUS: float = 2.0
const FIREBALL_DIRECT_RADIUS: float = 1.0   # 0,8 -> 1,0 (Nutzervorgabe 2026-12-11)
const FIREBALL_SPLASH_RADIUS: float = 3.0   # 2,5 -> 3,0 (Nutzervorgabe 2026-12-11)
## Fluggeschwindigkeit (m/s) jedes Feuerregen-Bolts (bis 2026-12-12 auch des Feuerballs).
const FIREBALL_BOLT_SPEED: float = 16.0
## Fluggeschwindigkeit (m/s) des Feuerball-Zaubers der Schamanin: 40 % schneller als
## die Feuerregen-Bolts (Nutzervorgabe 2026-12-12, vorher 16).
const FIREBALL_SPELL_SPEED: float = FIREBALL_BOLT_SPEED * 1.4

# --- Blitz ---
const LIGHTNING_UNIT_DAMAGE: int = 240     # 4 x Brave-Leben
const LIGHTNING_BUILDING_STAGES: int = 2

# --- Insektenschwarm ---
const SWARM_LIFETIME: float = 10.0
const SWARM_RADIUS: float = 3.0
const SWARM_DPS: int = 10   # 5 -> 10 (Nutzervorgabe 2026-12-22)
## Flugtempo (m/s, Nutzervorgabe 2026-12-11: 1,5 -> 3,0) — noch langsamer als ein Brave (4,0), wer
## flieht, entkommt also; wer kaempft oder arbeitet, nicht.
const SWARM_SPEED: float = 3.0
## Zielverhalten (Nutzervorgabe 2026-12-11): der Schwarm zieht zur groessten Menschenmenge im
## Umkreis SWARM_SEEK_RADIUS — egal welchen Stammes, auch zu den eigenen Leuten (die er weiter nicht
## sticht). "Menschen" sind Einheiten zu Fuss: keine Golems, Fahrzeuge oder Flieger. Seit 2026-12-22
## zaehlen Tiere mit (Nutzervorgabe: sie gelten als Gegner). Eine Menge sind
## mindestens SWARM_SEEK_MIN_UNITS im Stichradius um eine von hoechstens SWARM_SEEK_SAMPLES geprueften
## Einheiten; ohne Menge treibt er wie bisher zufaellig. SWARM_SEEK_PULL ist der Anteil der Richtung
## zur Menge, der Rest bleibt Zufall (er "tendiert", er zielt nicht).
const SWARM_SEEK_RADIUS: float = 10.0
const SWARM_SEEK_MIN_UNITS: int = 3
const SWARM_SEEK_SAMPLES: int = 24
const SWARM_SEEK_PULL: float = 0.75
## Panik-Dauer (gilt auch für andere Panik-Quellen, z. B. Brand).
const PANIC_DURATION: float = 6.0

# --- Tornado ---
const TORNADO_LIFETIME: float = 10.0
const TORNADO_RADIUS: float = 2.2
## Alle X Sekunden +1 Zerstörungsstufe am überstrichenen Gebäude.
const TORNADO_STAGE_INTERVAL: float = 2.0
const TORNADO_FALL_DAMAGE: int = 30        # 1/2 Brave-Leben
## Schaden je Sekunde an ungehaerteten Golems, deren Trefferkreis den Bodenkreis des Trichters
## beruehrt (Nutzervorgabe 2026-12-22; sie werden nicht hochgewirbelt).
const TORNADO_GOLEM_DPS: float = 20.0

# --- Supertornado (großer Haupt-Trichter; Satelliten = normaler Tornado) ---
const SUPERTORNADO_RADIUS: float = 4.4                 # doppelt so breit (2 x 2.2)
const SUPERTORNADO_TOP_HEIGHT: float = 12.0            # 12 m hoch
const SUPERTORNADO_LIFETIME: float = 16.0              # 16 s
const SUPERTORNADO_GOLEM_DPS: float = 30.0             # wie TORNADO_GOLEM_DPS, nur der Haupt-Trichter
const SUPERTORNADO_SATELLITE_COUNT: int = 2
const SUPERTORNADO_SATELLITE_DIST: float = 6.0         # Spawn-Abstand der kleinen

# --- Feuerregen (Phase 10k: Dauerbeschuss statt Salve) ---
## Streuung +30 % (5,5 -> 7,2), Dauer 3 -> 20 s, und die Baelle fallen in
## ZUFAELLIGEN Abstaenden mit Mittel 0,3 s — es koennen also auch zwei kurz
## nacheinander kommen. BOLT_COUNT ist nur noch die Obergrenze gegen
## Endlosschleifen (~67 Baelle sind zu erwarten).
const FIRESTORM_BOLT_COUNT: int = 120
const FIRESTORM_SPREAD_RADIUS: float = 7.2
const FIRESTORM_DURATION: float = 20.0
## Zufaelliger Abstand zwischen zwei Baellen, gleichverteilt in [MIN, MAX];
## das Mittel ist FIRESTORM_INTERVAL_MEAN.
const FIRESTORM_INTERVAL_MIN: float = 0.05
const FIRESTORM_INTERVAL_MAX: float = 0.55
## Schaden je Ball (Nutzervorgabe) — KEIN Hochwirbeln, dafuer Brand.
const FIRESTORM_DIRECT_DAMAGE: int = 20
const FIRESTORM_SPLASH_DAMAGE: int = 10
## Radien je Ball (2026-12-11 vom Feuerball getrennt, als der auf 1,0 / 3,0 / 3,5 m wuchs):
## Direkttreffer, Schaden/Brand/Gebaeudeschaden, Schub ohne Schaden.
const FIRESTORM_DIRECT_RADIUS: float = 0.8
const FIRESTORM_SPLASH_RADIUS: float = 2.5
const FIRESTORM_PUSH_RADIUS: float = 3.2
## Gebaeudeschaden je Ball. "Wie ein Nahkampfangriff von einem Krieger": ein
## Kriegerschlag ist MELEE_PUNCH/MELEE_KICK (6/8) x melee_strength() 3,0 = 18-24
## HP, die 20 liegen also genau in dieser Spanne. Ueber ~67 Baelle summiert das
## auf ~1340 HP im Zielgebiet — dass dabei Gebaeude fallen, ist gewollt.
const FIRESTORM_BUILDING_DAMAGE: int = 20
## Panik ausserhalb der Streuung: wer nah genug am Feuersturm steht, um ihn zu
## sehen, aber ausserhalb der Einschlaege ist, geraet in Panik. Die Schamanin ist
## global immun (Unit.is_panic_immune).
const FIRESTORM_PANIC_RADIUS: float = 11.5

# --- Erdbeben ---
const EARTHQUAKE_RADIUS: float = 7.0
const EARTHQUAKE_BUILDING_STAGES: int = 2
const EARTHQUAKE_UNIT_DAMAGE: int = 15     # 1/4 Brave-Leben

# --- Erdbeben-Lava (Phase 10c) ---
## EIN Lavateppich statt mehrerer Rinnsale: halbe Breite quer zur Fließrichtung,
## also entlang der Bruchkante (Nutzervorgabe — er soll auf ganzer Länge der
## Kante hinunterlaufen).
const EARTHQUAKE_LAVA_HALF_WIDTH: float = 5.0
## Versatz von der Bruchlinie auf die HEBUNGSSEITE (obere Kante).
const EARTHQUAKE_LAVA_EDGE_OFFSET: float = 0.8
## Wartezeit, bis der TerrainMorph die Kante geöffnet hat.
const EARTHQUAKE_LAVA_DELAY: float = 1.2
const EARTHQUAKE_LAVA_RANGE: float = 3.5

# --- Vulkan ---
## Phase 10k: breiter (5,0 -> 7,0) und mit echtem KRATER statt spitzem Kegel.
const VOLCANO_RADIUS: float = 7.0
## Lage des Kraterrands als Anteil des Radius — dort ist der hoechste Punkt, und
## der Kreis darin ist nach dem Ausbruch das kleine Gipfelplateau.
const VOLCANO_RIM_FRACTION: float = 0.55
## Tiefe der Mulde UNTER dem Rand. Die Lava quillt darin hoch, steigt ueber den
## Rand und laeuft dann aussen hinunter.
const VOLCANO_CRATER_DEPTH: float = 1.5
## Lebensdauer der Vulkanlava — laenger als LAVA_LIFETIME, weil es nur noch EINEN
## Schwall gibt (Nutzervorgabe) und der dafuer weiter kommen soll. 8 -> 12 s
## (Nutzervorgabe 2026-12-28): die Front braucht rund 9 s bis VOLCANO_LAVA_RANGE.
const VOLCANO_LAVA_LIFETIME: float = 12.0
## So weit laeuft die Lava ueber den Bergfuss (VOLCANO_RADIUS) hinaus, in Metern: 0,5 -> 3,5
## (Nutzervorgabe 2026-12-28), ab der Mitte also 10,5 m. Muss mit dem halben Totem unter
## TOTEM_SAFE_RADIUS bleiben.
const VOLCANO_LAVA_RANGE: float = 3.5
## Lebensdauer der aktiven Vulkanzone (Lava/Stufenschaden).
const VOLCANO_ZONE_LIFETIME: float = 20.0
## Gezählte Lavastöße je Ausbruch (robust gegen spätere Lifetime-Änderungen).
## EIN grosser Schwall statt zwei kleiner (Nutzervorgabe Phase 10k).
const VOLCANO_SURGE_COUNT: int = 1
## ACHTUNG: > LAVA_MOLTEN_TIME + LAVA_BUILDING_CONTACT_GRACE schaltet den
## Gebäudeschaden des Vulkans still ab (Herleitung in plans/10c).
const VOLCANO_SURGE_INTERVAL: float = 3.5
## Feuerbaelle beim Ausbruch (Nutzervorgabe 2026-12-11): der Krater spuckt
## zusaetzlich zur Lava echte Katapultgeschosse (SiegeShot, gleicher Einschlag)
## in zufaellige Richtungen, gezaehlt, vom Gipfel aus. 9 -> 14 (Nutzervorgabe 2026-12-28),
## bei gleichem Abstand: der Krater spuckt also laenger.
const VOLCANO_BOMB_COUNT: int = 14
## Weite waagerecht gemessen AB DEM BERGFUSS (VOLCANO_RADIUS), nicht ab der Mitte:
## der Hang beansprucht keine Reichweite, jeder Ball landet ausserhalb davon
## (Nutzervorgabe 2026-12-11). Ab der Mitte also 12 bis 19 m.
const VOLCANO_BOMB_RANGE: float = 12.0
const VOLCANO_BOMB_MIN_RANGE: float = 5.0
## Zufaelliger Abstand zwischen zwei Baellen (s), 14 Baelle also ueber ~7 s.
const VOLCANO_BOMB_INTERVAL_MIN: float = 0.25
const VOLCANO_BOMB_INTERVAL_MAX: float = 0.75

# --- Ebene / Absinken / Landbrücke ---
const FLATTEN_HALF_EXTENT: float = 7.8     # halbe Kantenlänge des Quadrats
const SINK_RADIUS: float = 6.0
const SINK_DEPTH: float = 3.0
const LANDBRIDGE_HALF_WIDTH: float = 1.6

# --- Klippensturz (Kampf-Stoß / Rollen über eine Klippenkante) ---
## Mindest-Höhendifferenz (m) voraus, ab der ein Sturz statt eines Stopps an der
## Kante ausgelöst wird — knapp über MAX_SLOPE (1.5), damit begehbare Steilhänge
## nicht auslösen.
const CLIFF_FALL_MIN_DROP: float = 1.6
## Sample-Distanz voraus (m), um die tiefer liegende Fläche jenseits der Kante zu treffen.
const CLIFF_PROBE_DIST: float = 2.0
## Fallschaden pro gestürztem Meter, gedeckelt auf 1/2 Brave-Leben.
const CLIFF_FALL_DAMAGE_PER_M: float = 6.0
const CLIFF_FALL_MAX_DAMAGE: int = 30   # 30
## Rolldauer pro gestürztem Meter (s), geklemmt auf
## [MINI_ROLL_DURATION, CLIFF_ROLL_MAX_DURATION].
const CLIFF_ROLL_PER_M: float = 0.33
const CLIFF_ROLL_MAX_DURATION: float = 3.0
## Horizontale/vertikale Startgeschwindigkeit des Sturzes (m/s): der kleine
## Aufwärtsimpuls hebt die Einheit über die Kante, bevor sie hinabfällt.
const CLIFF_LAUNCH_SPEED: float = 4.0
const CLIFF_LAUNCH_UP: float = 3.5

# =============================================================================
# GEBÄUDE — Kosten, Leben, Ausbildung
# =============================================================================

## Schadensanteil pro Zerstörungsstufe (Stufen bei 30/60/90/100 %).
##
## ALLE Gebäude-HP wurden am 2026-09-08 um 50 % erhöht (Nutzervorgabe). Die
## Zerstörungsstufen sind bewusst RELATIV: apply_destruction_stages() rechnet
## ceil(BUILDING_STAGE_DAMAGE * max_health), also bleibt es bei jedem HP-Stand
## bei genau einer Stufe je Katapult-/Rammentreffer (vier Treffer = zerstört) —
## dieselbe Vorgabe. Schadensquellen mit FESTEM HP-Betrag wurden dabei bewusst
## NICHT nachgezogen und sind damit relativ ein Drittel schwächer:
## FIREWARRIOR_BUILDING_DAMAGE, FIRESTORM_BUILDING_DAMAGE (~67 -> ~100 Bälle je
## Gebäude) und RAID_DPS_PER_RAIDER (Nahkampf-Abriss 50 % länger).
const BUILDING_STAGE_DAMAGE: float = 0.3
## Schaden am Insassen beim Fernkampf-Rauswurf (Feuerkrieger-Stufe-1,
## Katapult-Treffer): 1 x Brave-Leben. Braves/Feuerkrieger sterben daran beim
## Ausrollen, zähere Einheiten (Krieger, Prediger, Schamanin) können den
## Rauswurf überleben; der normale Rollschaden kommt obendrauf.
const BUILDING_EJECT_RANGED_DAMAGE: int = 60
## Abriss-Schaden pro Nahkampf-Angreifer im Gebäude (HP/s).
const RAID_DPS_PER_RAIDER: float = 6.0
## Maximale gleichzeitige Nahkampf-Abreißer pro Gebäude.
const MAX_MELEE_RAIDERS: int = 15

# --- Abriss (Entf) & Bauverfall ---
## Erstattung beim Abriss OHNE erreichte Baustufe (build_progress == 0): das
## eingesetzte Holz kommt vollständig als Bodenstapel zurück.
const DEMOLISH_REFUND_UNBUILT: float = 1.0
## Erstattung ab Baustufe 1 und bei fertigen Gebäuden: drei Viertel.
const DEMOLISH_REFUND_BUILT: float = 0.75
## Abrissrate als Faktor auf Brave.BUILD_RATE (1.0 = gleich schnell wie Bauen).
## 0.5 = doppelt so lange wie Bauen: der Abriss lief mit 1.0 praktisch
## augenblicklich durch (Nutzerbefund 2026-08-04).
const DEMOLISH_RATE_FACTOR: float = 0.5
## BAUZEIT (Nutzervorgabe 2026-12-15; vorher pauschal 5 Arbeitersekunden je Gebaeude, mit 5 Arbeitern
## 1 s, gleich welches Gebaeude): zwei Teile hintereinander.
##   1. Holzanteil: BUILD_WORK_PER_WOOD Arbeitersekunden je Holz der Baukosten (wood_cost); die Arbeiter
##      teilen ihn sich, mehr Arbeiter = schneller. Begrenzt wie bisher durch das gelieferte Holz.
##   2. Abschluss: BUILD_FINISH_TIME Sekunden am Ende, sobald alles Holz da und der Holzanteil fertig
##      ist; laeuft, solange mindestens ein Arbeiter baut, mehr Arbeiter beschleunigen ihn nicht.
## Bauzeit = BUILD_FINISH_TIME + BUILD_WORK_PER_WOOD x Holz / Arbeiter: Wachturm (4 Holz) mit 5 Arbeitern
## 5,6 s, Kaserne (10) 8 s, Ritualkammer (20) 12 s; mit 20 Arbeitern 4,4 / 5 / 6 s. Hausausbauten nur
## den Holzanteil (HUT_UPGRADE_WOOD_COST x BUILD_WORK_PER_WOOD = 8 Arbeitersekunden), ohne Abschluss.
## Abriss unveraendert (Brave.BUILD_RATE x DEMOLISH_RATE_FACTOR auf den Fortschritt).
const BUILD_WORK_PER_WOOD: float = 2.0
const BUILD_FINISH_TIME: float = 4.0
## Sekunden ohne jeden Baufortschritt (kein Holz, keine Planierung, kein
## Aufbau), nach denen eine Baustelle von selbst verfällt.
const CONSTRUCTION_STALL_TIMEOUT: float = 120.0
## Erstattung einer verfallenen Baustelle (Anteil des gelieferten Holzes).
const CONSTRUCTION_STALL_REFUND: float = 1.0

# --- Baustellen-Robustheit (Phase 10i) ---
## Eine Planierzelle, die so lange von keinem Arbeiter erreicht wurde, fällt aus
## der Pflichtliste — eine einzige unerreichbare Zelle darf keine Baustelle
## dauerhaft blockieren (sonst wird `foundation_done` nie true und damit ist
## `add_build_progress` für immer gesperrt).
const FLATTEN_CELL_TIMEOUT: float = 25.0
## Weg zum Eingang (Nutzervorgabe 2026-12-11): ist die Tür nach dem Einebnen nicht
## mehr vom Umland aus begehbar (Eingang am Hang), ebnen die Arbeiter einen Weg von
## der Tür bis zu begehbarem Boden mit ein — höchstens so viele Zellen lang …
const ENTRANCE_PATH_MAX_CELLS: int = 12
## … und mit höchstens diesem Höhenunterschied je Meter (Rampe). Unter
## Unit.STEEP_ROLL_SLOPE (1,0), damit niemand die Rampe hinunterrollt.
const ENTRANCE_PATH_SLOPE: float = 0.9
## Absolutes Limit für eine Baustelle, die NIE in die Bauphase kommt
## (build_progress == 0). Fängt den Fall, in dem Teilbuchungen den
## Signatur-Timer von CONSTRUCTION_STALL_TIMEOUT immer wieder zurückstellen.
const CONSTRUCTION_NO_START_TIMEOUT: float = 180.0

## Bauplan-Größen (Footprint in Zellen, Breite x Tiefe; 1 Zelle = 1 m).
## Der Eingang liegt auf der Südseite; nicht-quadratische Footprints werden
## beim Drehen automatisch getauscht.
const HUT_FOOTPRINT: Vector2i = Vector2i(4, 4)
const WARRIOR_CAMP_FOOTPRINT: Vector2i = Vector2i(5, 5)
const TEMPLE_FOOTPRINT: Vector2i = Vector2i(6, 6)
const FIREWARRIOR_CAMP_FOOTPRINT: Vector2i = Vector2i(8, 8)
const FORESTER_FOOTPRINT: Vector2i = Vector2i(2, 4)
const WORKSHOP_FOOTPRINT: Vector2i = Vector2i(7, 4)
## Schmale Front, tiefe Halle (2026-09-08, war 6 x 4): die Rammenwerkstatt
## ist damit keine breite Kopie der Katapultwerkstatt mehr.
const FIRERAM_WORKSHOP_FOOTPRINT: Vector2i = Vector2i(3, 6)
const AIRSHIP_WHARF_FOOTPRINT: Vector2i = Vector2i(8, 8)
const WATCHTOWER_FOOTPRINT: Vector2i = Vector2i(2, 2)
const WOOD_DEPOT_FOOTPRINT: Vector2i = Vector2i(1, 1)
const REINCARNATION_SITE_FOOTPRINT: Vector2i = Vector2i(3, 3)
## Freier Rand um jedes Gebaeude (Zellen = Meter, Nutzervorgabe 2026-11-16): ein neuer
## Bauplatz darf keiner Zelle eines anderen Gebaeudes (auch einer Baustelle) naeher
## kommen als so viele Zellen - zwischen zwei Gebaeuden bleibt also mindestens
## dieser Abstand frei. 0 = dicht an dicht wie bisher.
const BUILDING_MIN_GAP: int = 1
## Vor dem Eingang reicht der freie Rand so viele Zellen WEITER (Nutzervorgabe
## 2026-11-23: "1 m weiter vorgezogen" - vorher liess sich der Eingang durch enges
## Bauen versperren). Gilt fuer den Eingang des neuen Bauplatzes UND fuer die
## Eingaenge der stehenden Gebaeude, in einem Streifen von Tuerzelle +-
## BUILDING_ENTRANCE_APRON_HALF_WIDTH Zellen.
const BUILDING_ENTRANCE_EXTRA_GAP: int = 1
const BUILDING_ENTRANCE_APRON_HALF_WIDTH: int = 1

# --- Lebenspunkte der Gebaeude (Nutzervorgabe 2026-12-21: einheitlich aus den Kosten) ---
## LP = Kosten x Satz x Faktor. Der Satz: BUILDING_HP_PER_WOOD je Holz, BUILDING_HP_PER_BOARD je Brett
## (2,5-mal ein Holz). Der Faktor je Gebaeude: HP_FRAGILE, HP_NORMAL oder HP_REINFORCED. Es zaehlt
## immer der Vollpreis (Rabatte wie der der Feenkoenigin beim Huettenausbau bleiben aussen vor).
## Reinkarnationsplatz und Totem sind unverwundbar und rechnen nicht mit.
const BUILDING_HP_PER_WOOD: float = 60.0
const BOARD_BUILDING_HP_MULT: float = 2.5
const BUILDING_HP_PER_BOARD: float = BUILDING_HP_PER_WOOD * BOARD_BUILDING_HP_MULT
const HP_FRAGILE: float = 0.5
const HP_NORMAL: float = 1.0
const HP_REINFORCED: float = 2.0

# --- Hütte (Phase 10f: klein und billig, in vier Stufen zum Wohnpalast) ---
const HUT_WOOD_COST: int = 7               # war 12, dann 8 (10h)
const HUT_HP_FACTOR: float = HP_NORMAL
const HUT_HP: int = int(HUT_WOOD_COST * BUILDING_HP_PER_WOOD * HUT_HP_FACTOR)   # == HUT_HP_PER_STAGE[0]
## Plätze/Arbeiter/Leben je Ausbaustufe (Index = Stufe 0..4). Stufe 4 bringt
## bewusst +11 statt +8 Plätze — der Wohnpalast ist der Lohn für den Vollausbau.
## Ein Platz kostet damit 0,8 Holz auf Stufe 0 (8/10) und 0,62 im Vollausbau
## (28/45) — vorher waren es 0,3 (12/40), Wohnraum ist also doppelt so teuer.
const HUT_CAPACITY_PER_STAGE: Array[int] = [10, 18, 26, 34, 45]
const HUT_CREW_PER_STAGE: Array[int] = [2, 3, 4, 5, 6]
## Leben je Stufe aus dem verbauten Holz (Grundbau + HUT_UPGRADE_WOOD_COST je Ausbau, Vollpreis):
## 420 / 660 / 900 / 1140 / 1380 (bis 2026-12-21 450 / 510 / 570 / 630 / 720).
const HUT_HP_PER_STAGE: Array[int] = [
	HUT_HP,
	int((HUT_WOOD_COST + HUT_UPGRADE_WOOD_COST) * BUILDING_HP_PER_WOOD * HUT_HP_FACTOR),
	int((HUT_WOOD_COST + 2 * HUT_UPGRADE_WOOD_COST) * BUILDING_HP_PER_WOOD * HUT_HP_FACTOR),
	int((HUT_WOOD_COST + 3 * HUT_UPGRADE_WOOD_COST) * BUILDING_HP_PER_WOOD * HUT_HP_FACTOR),
	int((HUT_WOOD_COST + 4 * HUT_UPGRADE_WOOD_COST) * BUILDING_HP_PER_WOOD * HUT_HP_FACTOR),
]
const HUT_MAX_UPGRADE_STAGE: int = 4
## Sekunden je Brave und ARBEITER: die Rate ist linear in der Besatzung, es gibt
## keinen Voll-Besatzungs-Bonus mehr. Stufe 0 (2 Arbeiter) 15 s/Brave,
## Stufe 4 (6 Arbeiter) 5 s/Brave.
const HUT_SPAWN_SECONDS_PER_WORKER: float = 30.0
## Wartezeit nach Fertigstellung bzw. nach dem letzten Ausbau, bis das nächste
## Upgrade fällig wird.
const HUT_UPGRADE_DELAY: float = 90.0
const HUT_UPGRADE_WOOD_COST: int = 4       # war 5 (10h)
## Tempo-Faktor der Ausbauarbeit (seit 2026-12-15: auf HUT_UPGRADE_WOOD_COST x BUILD_WORK_PER_WOOD
## Arbeitersekunden, Hut.upgrade_work_seconds).
const HUT_UPGRADE_RATE_FACTOR: float = 1.0
## Ein Ausbau STARTET nur, wenn in diesem Radius überhaupt Holz erreichbar ist
## (Bäume, Bodenstapel oder ein Holzlager mit Bestand) — sonst würde die Hütte
## ihre Besatzung in eine aussichtslose Holzsuche auswerfen.
const HUT_UPGRADE_WOOD_RADIUS: float = 40.0
## Kein Fortschritt so lange -> Ausbau abbrechen und das gelieferte Holz am
## Bauplatz zurückgeben (Muster CONSTRUCTION_STALL_TIMEOUT). Fängt den Fall,
## dass die ausgeworfene Besatzung unterwegs stirbt oder abgezogen wird.
const HUT_UPGRADE_STALL_TIMEOUT: float = 120.0

# --- Kaserne (Krieger) ---
const WARRIOR_CAMP_WOOD_COST: int = 10
const WARRIOR_CAMP_HP_FACTOR: float = HP_REINFORCED
const WARRIOR_CAMP_HP: int = int(WARRIOR_CAMP_WOOD_COST * BUILDING_HP_PER_WOOD * WARRIOR_CAMP_HP_FACTOR)   # 600 until 2026-12-21
const WARRIOR_CAMP_TRAINING_TIME: float = 2.0   # war 3,0 (Nutzervorgabe 2026-11-21: -1 s)

# --- Tempel (Prediger) ---
const TEMPLE_WOOD_COST: int = 15
const TEMPLE_HP_FACTOR: float = HP_NORMAL
const TEMPLE_HP: int = int(TEMPLE_WOOD_COST * BUILDING_HP_PER_WOOD * TEMPLE_HP_FACTOR)   # 660 until 2026-12-21
const TEMPLE_TRAINING_TIME: float = 4.0   # war 5,0 (Nutzervorgabe 2026-11-21: -1 s)

# --- Feuertempel (Feuerkrieger) ---
const FIREWARRIOR_CAMP_WOOD_COST: int = 18  # war 20 (10h)
const FIREWARRIOR_CAMP_HP_FACTOR: float = HP_NORMAL
const FIREWARRIOR_CAMP_HP: int = int(FIREWARRIOR_CAMP_WOOD_COST * BUILDING_HP_PER_WOOD * FIREWARRIOR_CAMP_HP_FACTOR)   # 900 until 2026-12-21
const FIREWARRIOR_CAMP_TRAINING_TIME: float = 3.0   # war 4,0 (Nutzervorgabe 2026-11-21: -1 s)

# --- Förster ---
const FORESTER_WOOD_COST: int = 15   # war 18 (Nutzervorgabe 2026-11-21)
const FORESTER_HP_FACTOR: float = HP_FRAGILE
const FORESTER_HP: int = int(FORESTER_WOOD_COST * BUILDING_HP_PER_WOOD * FORESTER_HP_FACTOR)   # 375 until 2026-12-21
## Mana/s je aktivem Arbeiter im Gebäude (Phase 10k: 1,5 -> 0,6; eine volle
## Försterei kostet damit 2,4 Mana/s). Mit 1,5 hätten fünf Förstereien nach der
## gedämpften Manakurve das GESAMTE Einkommen aufgefressen.
const FORESTER_MANA_PER_WORKER: float = 0.6
## Arbeiter-Sekunden pro gepflanztem Baum (4 Arbeiter -> 7,5 s; Nutzervorgabe 2026-11-21, vorher 50).
const FORESTER_PLANT_WORK_PER_TREE: float = 30.0

# --- Katapultwerkstatt ---
const WORKSHOP_WOOD_COST: int = 12          # war 13 (10h)
const WORKSHOP_HP_FACTOR: float = HP_NORMAL
const WORKSHOP_HP: int = int(WORKSHOP_WOOD_COST * BUILDING_HP_PER_WOOD * WORKSHOP_HP_FACTOR)   # 525 until 2026-12-21
## Arbeiter-Sekunden pro Katapult (3 Arbeiter -> 20 s).
## Beim Katapult fallen 10 Arbeitersekunden je Holz an.
const WORKSHOP_WORK_PER_CATAPULT: float = 60.0
const WORKSHOP_CATAPULT_WOOD: int = 6   # 5 vom 2026-11-21 bis 2026-12-29 (Nutzervorgabe), davor schon 6

# --- Feuerrammenwerkstatt ---
const FIRERAM_WORKSHOP_WOOD_COST: int = 8   # war 10 (Nutzervorgabe 2026-11-21), davor 11 (10h)
const FIRERAM_WORKSHOP_HP_FACTOR: float = HP_NORMAL
const FIRERAM_WORKSHOP_HP: int = int(FIRERAM_WORKSHOP_WOOD_COST * BUILDING_HP_PER_WOOD * FIRERAM_WORKSHOP_HP_FACTOR)   # 525 until 2026-12-21
## Arbeiter-Sekunden pro Feuerramme (3 Arbeiter -> ~13 s).
const FIRERAM_WORK_PER_RAM: float = 40.0
const FIRERAM_WOOD: int = 3   # war 4 (Nutzervorgabe 2026-11-21)

# --- Luftschiffwerft ---
const AIRSHIP_WHARF_WOOD_COST: int = 18   # war 20 (Nutzervorgabe 2026-11-21)
const AIRSHIP_WHARF_HP_FACTOR: float = HP_NORMAL
const AIRSHIP_WHARF_HP: int = int(AIRSHIP_WHARF_WOOD_COST * BUILDING_HP_PER_WOOD * AIRSHIP_WHARF_HP_FACTOR)   # 750 until 2026-12-21
const WHARF_WORKER_SLOTS: int = 4
## Arbeiter-Sekunden pro Luftschiff (4 Arbeiter -> 20 s).
const WHARF_WORK_PER_AIRSHIP: float = 80.0
const WHARF_AIRSHIP_WOOD: int = 7   # war 8 (Nutzervorgabe 2026-11-21)
## Arbeitersekunden pro Bolzenwerfer Ausf. A (4 Techniker -> 15 s).
const WHARF_WORK_PER_FLAK: float = 60.0

# --- Holzstation ---
const WOOD_DEPOT_WOOD_COST: int = 1
const WOOD_DEPOT_HP_FACTOR: float = HP_REINFORCED
const WOOD_DEPOT_HP: int = int(WOOD_DEPOT_WOOD_COST * BUILDING_HP_PER_WOOD * WOOD_DEPOT_HP_FACTOR)   # 180 until 2026-12-21
## Storage cap = 5 stock piles x WoodPile.MAX_AMOUNT (Nutzervorgabe 2026-12-06,
## war 20 = 4 Stapel: der fünfte steht in der Mitte des Regals).
const WOOD_DEPOT_CAPACITY: int = 25

# --- Wachturm ---
const WATCHTOWER_WOOD_COST: int = 5   # 4 until 2026-12-21 (user spec: Manazweig)
const WATCHTOWER_HP_FACTOR: float = HP_NORMAL
const WATCHTOWER_HP: int = int(WATCHTOWER_WOOD_COST * BUILDING_HP_PER_WOOD * WATCHTOWER_HP_FACTOR)   # 375 until 2026-12-21
## Reichweiten-Bonus für stationierte Fernkämpfer/Prediger.
const WATCHTOWER_RANGE_BONUS: float = 3.0
## Wachtürme sind klein: weniger gleichzeitige Abreißer als der Standard.
const WATCHTOWER_MAX_RAIDERS: int = 5
## Ab dieser Zerstoerungsstufe fliegt die Besatzung raus (Nutzervorgabe 2026-12-28, vorher 1).
const WATCHTOWER_EJECT_STAGE: int = 2
## Zauberbann (Nutzervorgabe 2026-12-07, Phase 10m): ein BEMANNTER Wachturm verbietet
## gegnerischen Schamaninnen jeden Zauber, dessen Zielpunkt (bei Flaechenzaubern der
## Mittelpunkt) in diesem Radius um den Turm liegt — so weit, wie ein Feuerkrieger vom
## Turm aus wirft. Abgeleitet, damit er beim Balancing mitwandert.
const WATCHTOWER_SPELL_WARD_RADIUS: float = FIREWARRIOR_FIRE_RANGE + WATCHTOWER_RANGE_BONUS

# --- Bretter, Saegewerk, verstaerkter Wachturm (Paket 2, Nutzervorgabe 2026-12-20) ---
## Bretter sind das zweite Baumaterial: das Saegewerk saegt sie aus Holz. Sie liegen wie
## Holz in Stapeln (gemischt mit Holz, zusammen WoodPile.MAX_AMOUNT Stueck), brennen und
## fliegen mit dem Wirbelsturm. Ein Arbeiter traegt WORKER_CARRY_CAPACITY Bretter, nie
## Holz und Bretter zugleich.
## Saegewerk (nach der Ausbildungshalle): 7 x 7 Felder, Eingang Sued.
const SAWMILL_FOOTPRINT: Vector2i = Vector2i(7, 7)   # war 6 x 4 (Nutzervorgabe 2026-12-20 abends: knapp unter dem Feuertempel 8 x 8)
const SAWMILL_WOOD_COST: int = 12
const SAWMILL_HP_FACTOR: float = HP_NORMAL
const SAWMILL_HP: int = int(SAWMILL_WOOD_COST * BUILDING_HP_PER_WOOD * SAWMILL_HP_FACTOR)   # 450 until 2026-12-21
## Arbeitsplaetze fuer Braves (wie die Werkstatt: sie wohnen drin, holen Holz).
const SAWMILL_WORKER_SLOTS: int = 4
## Aus so viel Holz wird ein Brett.
const SAWMILL_WOOD_PER_BOARD: int = 2
## Arbeitersekunden je Brett (4 Arbeiter: 5 s).
const SAWMILL_WORK_PER_BOARD: float = 20.0
## Bretterlager des Saegewerks (4 Stapel zu 5); voll = es wird nicht weitergesaegt.
const SAWMILL_BOARD_STORAGE: int = 20
## Holzvorrat, den die Arbeiter am Eingang bereithalten (zwei Bretter).
const SAWMILL_STOCK_WOOD: int = 4
## Auslieferung der Bretter (Nutzervorgabe 2026-12-20 spaet): ist das Lager voll, traegt
## ein Arbeiter es ganz leer, Braves per Rechtsklick auf das volle Saegewerk ebenso. Ziel:
## der gesetzte Sammelpunkt, sonst der naechste Holzstapel bzw. die naechste Holzstation in
## dieser Reichweite (vom Eingang), sonst so weit vor dem Eingang.
const SAWMILL_BOARD_HAUL_RANGE: float = 25.0
const SAWMILL_FRONT_DROP: float = 3.0
## So weit um eine Bretter-Baustelle suchen Arbeiter Bretter (Saegewerk, Holzstation).
const BOARD_FETCH_RADIUS: float = 60.0
## Verstaerkter Wachturm: eigenes Gebaeude (Bretter statt Holz), groesser und zaeher.
const REINFORCED_WATCHTOWER_FOOTPRINT: Vector2i = Vector2i(3, 3)
const REINFORCED_WATCHTOWER_BOARD_COST: int = 7   # 4 bis 2026-12-28 (Nutzervorgabe)
const REINFORCED_WATCHTOWER_HP_FACTOR: float = HP_REINFORCED
const REINFORCED_WATCHTOWER_HP: int = int(REINFORCED_WATCHTOWER_BOARD_COST * BUILDING_HP_PER_BOARD * REINFORCED_WATCHTOWER_HP_FACTOR)   # 1500 until 2026-12-21
const REINFORCED_WATCHTOWER_CREW: int = 3
## Ab dieser Zerstoerungsstufe fliegt die Besatzung raus (Nutzervorgabe 2026-12-28; der
## Wachturm verliert sie eine Stufe frueher, WATCHTOWER_EJECT_STAGE). Ein Sturm wirft sie weiterhin sofort hinaus.
const REINFORCED_WATCHTOWER_EJECT_STAGE: int = 3
## Bolzenwerfer auf der drehbaren Plattform (Nutzervorgabe 2026-12-28): die ersten beiden der
## Besatzung bedienen ihn. Feuerrate, Magazin und Nachladen wie beim Bolzenwerfer Ausf. B,
## Reichweite 15 m und Mindestreichweite 1 m ab der Turmachse, rundum schwenkbar.
const TOWER_BALLISTA_CREW: int = 2
## Einer allein: Feuer- und Nachladerate mal diesem Wert (Nutzervorgabe 2026-12-28).
const TOWER_BALLISTA_SINGLE_RATE: float = 0.5
const TOWER_BALLISTA_RANGE: float = 15.0
const TOWER_BALLISTA_MIN_RANGE: float = 1.0
const TOWER_BALLISTA_SHOT_INTERVAL: float = STEAM_TANK_CROSSBOW_SHOT_INTERVAL
const TOWER_BALLISTA_MAGAZINE: int = STEAM_TANK_CROSSBOW_MAGAZINE
const TOWER_BALLISTA_RELOAD_TIME: float = STEAM_TANK_CROSSBOW_RELOAD_TIME
const TOWER_BALLISTA_TURN_RATE: float = STEAM_TANK_TURRET_TURN_RATE   # rad/s, Plattform
const TOWER_BALLISTA_TILT_RATE: float = 4.0   # rad/s, Neigung
## Trifft der Bolzen steiler als so auf den Boden, gleitet er nicht weiter, sondern schlaegt ein:
## Flaechenschaden mit der Trefferreaktion des Volltreffers (wegstossen, umwerfen). Flacher
## gleitet er wie gewohnt bis zur vollen Reichweite. Auf ebenem Boden liegt die Grenze bei
## gut 12 m vom Turm.
const TOWER_BOLT_GLIDE_ANGLE: float = 0.43633231   # 25 Grad
const TOWER_BOLT_BURST_RADIUS: float = 1.0
const TOWER_BOLT_BURST_DAMAGE: int = 10
## Zauberbann 15 m statt 12 m.
const REINFORCED_WATCHTOWER_SPELL_WARD_RADIUS: float = 15.0
## Sicht 18 m statt 15 m (Nebel des Krieges).
const FOG_SIGHT_REINFORCED_WATCHTOWER: float = 18.0

# --- Dampfmaschinenhalle und Dampfpanzer (Paket 3, Nutzervorgabe 2026-12-20 nachts) ---
## Bauzeit der Brettergebaeude: der Materialanteil je Brett ist halb so lang wie je Holz,
## der Abschluss (BUILD_FINISH_TIME) bleibt (Building.build_work_seconds).
const BUILD_WORK_PER_BOARD: float = BUILD_WORK_PER_WOOD * 0.5
## Dampfmaschinenhalle (nach dem Saegewerk): 8 x 10 Felder, 13 Bretter (bis 2026-12-21 15), nur
## Techniker. Lebenspunkte nach BUILDING_HP_PER_BOARD (bis 2026-12-21 erst 750, dann 2708).
const STEAM_FACTORY_FOOTPRINT: Vector2i = Vector2i(8, 10)
const STEAM_FACTORY_BOARD_COST: int = 13   # 15 until 2026-12-21 (user spec)
const STEAM_FACTORY_HP_FACTOR: float = HP_NORMAL
const STEAM_FACTORY_HP: int = int(STEAM_FACTORY_BOARD_COST * BUILDING_HP_PER_BOARD * STEAM_FACTORY_HP_FACTOR)   # 2708 until 2026-12-21
const STEAM_FACTORY_WORKER_SLOTS: int = 3   # 4 until 2026-12-21 (user spec)
## Arbeitersekunden je Brett in der Dampfmaschinenhalle, unabhängig von der Werft.
const STEAM_WORK_PER_BOARD: float = 5.0
## Tierzucht (Natur-Richtung, Nutzervorgabe 2026-12-20 nachts): 20 Holz (bis 2026-12-29 25), 3 Arbeiter (Braves; bis 2026-12-21 6, dann 5),
## 3 Holz und 30 Arbeitersekunden je Fleisch, bis 25 Holz Vorrat vor dem Gebaeude, bis 10
## Fleisch auf der Halde (im Modell sichtbar). Ein Fleisch gibt 10 einquartierten Leuten
## 90 s lang mehr Vermehrungsrate: +75 % unter 200 Bevoelkerung, sonst +50 % (bis 2026-12-21
## +50/+35 %); stackt nicht. Bei voller Bevoelkerung ruht das Fleisch (Tribe.meat_paused).
const ANIMAL_FARM_WOOD_COST: int = 20   # 25 until 2026-12-29 (user spec, with the Naturhain)
const ANIMAL_FARM_FOOTPRINT: Vector2i = Vector2i(7, 5)
const ANIMAL_FARM_HP_FACTOR: float = HP_FRAGILE
const ANIMAL_FARM_HP: int = int(ANIMAL_FARM_WOOD_COST * BUILDING_HP_PER_WOOD * ANIMAL_FARM_HP_FACTOR)   # 450 until 2026-12-21
const ANIMAL_FARM_WORKER_SLOTS: int = 3   # 6 until 2026-12-21, then 5; 3 since 2026-12-21 (user spec: one farm fed ~100 hut crew)
const ANIMAL_FARM_WOOD_PER_MEAT: int = 3
const ANIMAL_FARM_WORK_PER_MEAT: float = 30.0
const ANIMAL_FARM_STOCK_WOOD: int = 25
const ANIMAL_FARM_MEAT_STORAGE: int = 10
## Naturhain (Nutzervorgabe 2026-12-29): folgt auf die Tierzucht und bildet je
## NATURE_GROVE_BRAVES_PER_UNIT Braves in 5 s zu einem Hirschkrieger aus.
const NATURE_GROVE_WOOD_COST: int = 20
const NATURE_GROVE_FOOTPRINT: Vector2i = Vector2i(5, 5)
const NATURE_GROVE_HP_FACTOR: float = HP_NORMAL
const NATURE_GROVE_HP: int = int(NATURE_GROVE_WOOD_COST * BUILDING_HP_PER_WOOD * NATURE_GROVE_HP_FACTOR)
const NATURE_GROVE_TRAINING_TIME: float = 5.0
const NATURE_GROVE_BRAVES_PER_UNIT: int = 2
const MEAT_BUFF_TIME: float = 90.0
const MEAT_BUFF_PEOPLE: int = 10
const MEAT_BONUS_SMALL_TRIBE: float = 0.75   # 0.5 until 2026-12-21 (user spec)
const MEAT_BONUS_LARGE_TRIBE: float = 0.5   # 0.35 until 2026-12-21 (user spec)
const MEAT_BONUS_POPULATION: int = 200
## Kosten der beiden Dampfpanzer in Brettern.
const STEAM_TANK_CROSSBOW_BOARDS: int = 4
const STEAM_TANK_CANNON_BOARDS: int = 7   # 5, then 6 until 2026-12-21 (user spec)
## Gemeinsame Werte der Dampfpanzer: genau 4 Techniker (ohne 4 weder Fahren noch Schiessen),
## Besatzung geschuetzt im Inneren, Tempo 3 m/s, Lebenspunkte und 3 Zerstoerungsstufen
## wie ein Gebaeude, Explosion bei 0 LP (Besatzung stirbt), hoechstens 4 Nahkaempfer.
const STEAM_TANK_CREW: int = 4
const STEAM_TANK_SPEED: float = 3.0
const STEAM_TANK_MAX_MELEE: int = 4
## Halber Schaden durch Feuerkrieger und Bolzen (Bolzenwerfer, Bolzenpanzer).
const STEAM_TANK_RANGED_DAMAGE_MULT: float = 0.5
## Panzer machen gegen Golems doppelten Schaden.
const STEAM_TANK_GOLEM_DAMAGE_MULT: float = 2.0
## Angriffsbewegung der Panzer und Luftschiffe (Nutzervorgabe 2026-12-21): an das naechste Ziel bis
## Reichweite - ATTACK_MOVE_RANGE_MARGIN heranfahren, stehen bleiben, bis es tot oder ausser Reichweite
## ist, dann weiter auf dem Pfad. Ein Ziel, das die Reichweite verlaesst, wird so lange nicht wieder
## angesteuert (ATTACK_MOVE_FLED_IGNORE_TIME, CrewedVehicle.ignore_fled_target) — kein Hinterherjagen.
## Der Abstand gilt auch fuer befohlene Angriffe des Panzers (SteamTank._engage_point).
const ATTACK_MOVE_RANGE_MARGIN: float = 1.0
const ATTACK_MOVE_FLED_IGNORE_TIME: float = 8.0
## Selbstheilung der Panzer (Nutzervorgabe 2026-12-21; vorher heilten sie gar nicht): ausserhalb
## des Kampfes wie Einheiten (REGEN_DELAY ohne Treffer, eigenen Schuss oder Ueberfahren), dann
## STEAM_TANK_REGEN_RATE Leben je Sekunde — nur mit Besatzung an Bord (SteamTank._tick_regen).
const STEAM_TANK_REGEN_DELAY: float = REGEN_DELAY
const STEAM_TANK_REGEN_RATE: float = 5.0
## Trampelschaden an Einheiten unter dem Panzer: flach 8 je Sekunde (in Takten).
const STEAM_TANK_TRAMPLE_DPS: float = 8.0
const STEAM_TANK_TRAMPLE_TICK: float = 0.5
## Zielsuche: so weit um den Panzer (Einheiten vor Gebaeuden), ueber der Reichweite.
const STEAM_TANK_AGGRO_MARGIN: float = 3.0
## Drehgeschwindigkeit des Turms (rad/s) und der Wanne beim Wenden.
const STEAM_TANK_TURRET_TURN_RATE: float = 3.0
const STEAM_TANK_TURN_RATE: float = 1.5   # 2.5 until 2026-12-21 (user spec: heavier)
## Gerade Wege wie die Golemin (Nutzervorgabe 2026-12-21): der Panzer faehrt die gerade Linie, solange
## auf ihr keine Gelaendestufe von STEAM_TANK_STRAIGHT_MAX_STEP Metern oder mehr auf einem Meter Weg
## liegt; Hang-Sperren des Rasters, Baeume und Einheiten halten ihn dort nicht auf, Gebaeude, geparkte
## Fahrzeuge, Wasser und der Rand schon (SteamTank._straight_clear). Sonst die normale Wegsuche,
## danach gerade gezogen (SteamTank._straighten).
const STEAM_TANK_STRAIGHT_MAX_STEP: float = 2.0
## Zu nahes Ziel (unter der Mindestreichweite der Kanone): der Panzer setzt zurueck, bis es so weit
## jenseits der Mindestreichweite liegt (SteamTank._back_off_from, Nutzervorgabe 2026-12-21).
const STEAM_TANK_MIN_RANGE_BACKOFF: float = 2.0
## Fahren nur in Richtung der Wanne, vorwaerts oder rueckwaerts (Nutzervorgabe 2026-12-21):
## steht sie quer, dreht der Panzer zuerst (Tempo x Ausrichtung). Rueckwaerts mit 60 % Tempo,
## ohne Ziel nur fuer kurze Wege (bis 12 m) nach hinten; mit Ziel, wenn nur so der Turm es
## erreicht (bis 30 m). Eine Wahl haelt mindestens 1,5 s.
const STEAM_TANK_REVERSE_SPEED_SHARE: float = 0.6
const STEAM_TANK_REVERSE_MAX_DIST: float = 12.0
const STEAM_TANK_REVERSE_COMBAT_DIST: float = 30.0
const STEAM_TANK_REVERSE_BEHIND_DOT: float = -0.35
const STEAM_TANK_DRIVE_HOLD: float = 1.5
## Bolzenpanzer: 150 Schuss/min, Magazin 25, 3 s Nachladen, 13 m, Turm +-100 Grad.
const STEAM_TANK_CROSSBOW_HP: int = 500
const STEAM_TANK_CROSSBOW_SHOT_INTERVAL: float = 60.0 / 150.0
const STEAM_TANK_CROSSBOW_MAGAZINE: int = 25
const STEAM_TANK_CROSSBOW_RELOAD_TIME: float = 3.0
const STEAM_TANK_CROSSBOW_RANGE: float = 13.0
const STEAM_TANK_CROSSBOW_TURRET_ARC: float = 1.7453293   # 100 Grad
## Kanonenpanzer: 1 Schuss je 1,9 s, Magazin 3, 3 s Nachladen, 15 m, Turm +-80 Grad,
## Schaden wie das Katapultgeschoss.
const STEAM_TANK_CANNON_HP: int = 700
const STEAM_TANK_CANNON_SHOT_INTERVAL: float = 1.9
const STEAM_TANK_CANNON_MAGAZINE: int = 3
const STEAM_TANK_CANNON_RELOAD_TIME: float = 3.0
const STEAM_TANK_CANNON_RANGE: float = 15.0
## Nutzervorgabe 2026-12-25: gegen Golems weiter, je volle GOLEM_RANGED_REACH_STEP Meter Golemhoehe so viele
## Meter (Katapult: GOLEM_RANGED_REACH_BONUS). Kommt auf die Reichweite ab Rand des Zielkreises. Nur die Kanone.
const STEAM_TANK_CANNON_GOLEM_REACH_BONUS: float = 1.5
const STEAM_TANK_CANNON_MIN_RANGE: float = 3.0
const STEAM_TANK_CANNON_TURRET_ARC: float = 1.3962634   # 80 Grad

# --- Reinkarnationsplatz ---
const REINCARNATION_SITE_HP: int = 750

# =============================================================================
# STAMM / WIRTSCHAFT
# =============================================================================

## Mana/s je wirksamem Bevölkerungsmitglied (Phase 10k: 0,1 -> 0,11).
const MANA_BASE_RATE: float = 0.11

# --- Manakurve (Phase 10k) ----------------------------------------------------
# Die Erzeugung war linear und unbegrenzt: 1000 Anhänger lieferten das Zehnfache
# von 100. Ab MANA_SOFT_CAP dämpft eine logarithmische Kurve das auf ~1/4 je
# weiterem Kopf.
#
# WARUM GENAU DIESE ZAHLEN: sie sind nicht gefittet, sie fallen aus den
# Zielwerten heraus. 400/10000 = 0,04, also ist der Logarithmus bei 500
# Anhängern EXAKT ln(1,04) und der Bruch exakt 1 -> genau die doppelte
# Produktion. Bis 2026-12-29 lief die Kurve weiter (1000: 3,197-fach), siehe MANA_LATE_CAP.
# Der Beitrag des 101. Anhängers ist 25,5 % eines Kopfes unterhalb der Grenze
# und fällt bis 500 nur auf 24,5 % — die Kurve liegt also über ihre ganze Länge
# an der Vorgabe "ein Viertel je neuem Mitglied".
## Bis hierhin zählt jeder Anhänger voll (linear wie bisher).
const MANA_SOFT_CAP: int = 100
const MANA_LOG_SCALE: float = 10000.0
const MANA_LOG_BASE: float = 1.04
## Ab hier endet die Logarithmuskurve (Nutzervorgabe 2026-12-29): jeder weitere Anhaenger zaehlt
## fest MANA_LATE_SHARE eines vollen Kopfes (vorher rund 0,24). 1000 Anhaenger bringen damit das
## 2,75-Fache von 100 statt des 3,197-Fachen.
const MANA_LATE_CAP: int = 500
const MANA_LATE_SHARE: float = 0.15

## Mana/s je Trainingsgebäude, das GERADE ausbildet (Phase 10k). Bewusst
## derselbe Wert wie FORESTER_MANA_PER_WORKER — Nutzervorgabe: "so viel wie ein
## Försterarbeiter". Wer nur in der Warteschlange steht, kostet nichts, und
## Fahrzeugbau wie Hütten-Bevölkerung kosten GAR kein Mana (die Buchung hängt
## an TrainingBuilding.trainee, nicht an Building).
const TRAINING_MANA_PER_BUILDING: float = 0.6

## Zeitbudget der KI-Zauberwahl (Phase 10k): aktiv bleibt, was in so vielen
## Sekunden ladbar ist — ungefaehr eine Angriffswelle. Reicht es fuer keinen
## einzigen Zauber, laedt sie trotzdem den billigsten, denn Einkommen ohne
## Abnehmer verfaellt (kein Mana-Banking).
const AI_SPELL_TIME_BUDGET: float = 120.0
## Sparziel der KI (2026-11-22, AIState.spell_charge_plan): ein grosser Zauber laedt
## neben dem Alltagsvorrat mit, sobald das Einkommen ihn in so vielen Sekunden
## fuellen koennte. Ohne Sparziel lud die KI immer nur die billigsten Zauber nach
## (Feuerball und Schwarm werden staendig verbraucht) und kam an Erdbeben, Vulkan,
## Feuerregen, Supertornado und Golems praktisch nie heran.
const AI_SPELL_GOAL_TIME_BUDGET: float = 600.0
## Zauber-Heuristik der KI (2026-11-22): ab so vielen Bodenfeinden im Zauberradius
## gilt es als grosses Gefecht (Supertornado, Erdbeben, Feuerregen auf Truppen).
const AI_BIG_FIGHT_ENEMIES: int = 8
## Mindestens so viele Feinde im Wirkbereich fuer Supertornado / Erdbeben / Tornado /
## Hypnose auf Truppen.
const AI_SUPERTORNADO_MIN_ENEMIES: int = 8
const AI_EARTHQUAKE_MIN_ENEMIES: int = 6
const AI_TORNADO_MIN_ENEMIES: int = 4
const AI_HYPNOSIS_MIN_UNITS: int = 3
## Gebaeude im Wirkbereich, ab denen Erdbeben / Supertornado / Feuerregen auf ein Dorf lohnen.
const AI_EARTHQUAKE_MIN_BUILDINGS: int = 2
const AI_SUPERTORNADO_MIN_BUILDINGS: int = 3
const AI_FIRESTORM_MIN_BUILDINGS: int = 3
## Lohnt der Zauber? (Nutzervorgabe 2026-12-05, AIState.spell_worth_needed): die KI wirkt nur,
## wenn im Wirkbereich genug Gegnerwert steht — Kosten / AI_SPELL_MANA_PER_VALUE Punkte.
## Ein Brave ist 1 Punkt; Feuerball (30) lohnt also immer, Blitz (200) braucht 3,3 Punkte
## (Prediger, Schamanin, Golem, Gebäude), Feuerregen (700) 11,7 (rund 6 Soldaten), Vulkan
## (1400) 23,3 (ein halbes Dorf); der Wert muss die Schwelle UEBERSTEIGEN (seit 2026-12-11, sonst
## lohnte Absinken mit 320 daheim genau eine Huette). Vorher genügten Kopfzahlen, und Feuerregen fiel auf 5
## Braves, Erdbeben und Absinken auf eine einzelne Hütte.
const AI_SPELL_MANA_PER_VALUE: float = 60.0
## Daheim (Zielpunkt im Verteidigungsradius der eigenen Basis) zählt der Schutz des Dorfs mit:
## nur dieser Anteil des Werts ist nötig.
const AI_SPELL_HOME_WORTH_FACTOR: float = 0.75
## Alle Zauber voll: jedes Einkommen verfällt (kein Mana-Banking) — dann genügt dieser Anteil.
const AI_SPELL_OVERFLOW_WORTH_FACTOR: float = 0.25
## Wert je Einheit im Wirkbereich.
const AI_SPELL_VALUE_BRAVE: float = 1.0
const AI_SPELL_VALUE_SOLDIER: float = 2.0      # Krieger, Feuerkrieger
const AI_SPELL_VALUE_STAG_WARRIOR: float = 4.0 # Hirschkrieger, aus zwei Braves
const AI_SPELL_VALUE_PREACHER: float = 3.5     # bekehrt die eigene Armee
const AI_SPELL_VALUE_SHAMAN: float = 10.0
const AI_SPELL_VALUE_GOLEM_POWER: float = 2.5  # je AIGolems.power_of (Leben / 80)
const AI_SPELL_VALUE_VEHICLE: float = 4.0      # Katapult, Feuerramme, Luftschiff
## Wert je Gebäude im Wirkbereich (Baustellen halb).
const AI_SPELL_VALUE_HUT: float = 4.0
const AI_SPELL_VALUE_HUT_STAGE: float = 1.0    # je Ausbaustufe dazu
const AI_SPELL_VALUE_MAJOR_BUILDING: float = 6.0   # Lager, Tempel, Werkstätten, Werft
const AI_SPELL_VALUE_TOWER: float = 5.0
const AI_SPELL_VALUE_MINOR_BUILDING: float = 2.0   # Förster, Holzlager
## Zaubervorstoss (2026-11-22): die Schamanin zieht mit Begleitschutz zu einem
## feindlichen Dorf, sobald ein grosser Zauber geladen ist — auch ohne Angriffswelle.
## Mindestgroesse des Begleitschutzes, Anteil der Armee, Hoechstdauer in KI-Takten und
## Abstand zwischen zwei Vorstoessen.
const AI_RAID_MIN_ESCORT: int = 6
const AI_RAID_ESCORT_SHARE: float = 0.5
const AI_RAID_MAX_TICKS: int = 90
const AI_RAID_COOLDOWN_TICKS: int = 120
## Zielstamm der KI (Nutzervorgabe 2026-12-05, AIState.target_tribe_score). Vorher griff jede
## KI das feindliche Gebäude an, das ihrem Anker am nächsten lag — auf vier Basen im Kreis
## stehen sich die beiden Nachbarn des Spielers gegenüber, also fielen beide über den Stamm
## zwischen sich und danach über den Spieler her. Jetzt zählt der Abstand, aber jede ANDERE
## KI, die denselben Stamm schon angreift, verlängert ihn um diesen Anteil.
const AI_TARGET_GANGUP_PENALTY: float = 0.6
## Das bisherige Ziel wirkt um diesen Faktor näher (kein Hin und Her).
const AI_TARGET_KEEP_FACTOR: float = 0.85
## Wer uns in den letzten AI_TARGET_REVENGE_TICKS Takten im eigenen Gebiet angegriffen hat,
## wirkt um diesen Faktor näher.
const AI_TARGET_REVENGE_FACTOR: float = 0.75
const AI_TARGET_REVENGE_TICKS: int = 120
## Alle so viele KI-Takte wird das Ziel neu bewertet (im Angriff nur, wenn es wegfällt).
const AI_TARGET_REVIEW_TICKS: int = 30
## Zauber, die einen Vorstoss rechtfertigen (Belagerungszauber).
const AI_RAID_SPELLS: Array[StringName] = [&"volcano", &"earthquake", &"supertornado", &"firestorm"]
## Bann brechen (Phase 10m, Nutzervorgabe 2026-12-07): liegt das Ziel einer Welle oder eines
## Vorstosses im Zauberbann eines bemannten Wachturms, geht die KI zuerst auf diesen Turm.
## So viele Nahkaempfer (hoechstens so viele, wie Sturmplaetze frei sind) stuermen ihn, wenn sie
## naeher als AI_WARD_STORM_RADIUS stehen — der Sturm wirft die Besatzung raus, der Bann faellt.
## Katapulte und Feuerrammen nehmen den Turm unabhaengig von der Entfernung ins Visier.
const AI_WARD_STORM_UNITS: int = WATCHTOWER_MAX_RAIDERS
const AI_WARD_STORM_RADIUS: float = 20.0
## Hardcap Einheiten pro Stamm (zusätzlich zum Hütten-Bevölkerungslimit).
const TRIBE_MAX_UNITS: int = 1000

# --- Bäume ---
## Sekunden pro Wachstumsstufe (deterministisch; durch den Bodenfaktor des
## Baumtyps geteilt). Wachstum ist KONTINUIERLICH: `growth` (in Stufen) steigt
## mit Faktor / TREE_GROWTH_TIME pro Sekunde, die Holzstufe ist floor(growth),
## das Modell skaliert stufenlos (quantisiert, s. TreeResource.GROWTH_SCALE_QUANT).
const TREE_GROWTH_TIME: float = 75.0
## Holz-Ertrag je Wachstumsstufe (Index = Stufe 0..4).
const TREE_YIELDS: Array[int] = [0, 1, 2, 3, 4]
## Anteil der Baeume, der alle TreeManager.REPRO_INTERVAL (5 s) als moeglicher
## Elternbaum gezogen wird (Nutzervorgabe 2026-12-06). Vorher waren es fest 12
## Stichproben auf der ganzen Karte: auf grossen Karten vermehrte sich damit jeder
## Baum 3-4x langsamer. 0,12 = die alten 12 bei ~100 Baeumen (Startbestand der
## 144er-Karte); unter min(12, Bestand) faellt die Zahl nie.
const TREE_REPRO_SAMPLE_SHARE: float = 0.12

## Parameter je Baumtyp, indiziert per TreeResource.TreeType (STANDARD/LEAF/
## BAMBOO/PALM/THORN/FERN/MAGIC_THORN). "home" ist der Heimatboden des Typs ("grass" = Grasband,
## TerrainData.is_grass; "sand" = Strand, TerrainData.is_sand; "not_sand" = alles
## andere). growth_*/repro_*
## sind Multiplikatoren auf Wachstum/Vermehrung auf dem Heimatboden (home) und
## abseits davon (off); Faktor 0 heißt Pause bzw. keine Sprossen. max_stage
## begrenzt Wachstum UND Ertrag (Bambus: Stufe 2 = max. 2 Holz, Palme: Stufe 3 =
## max. 3 Holz über TREE_YIELDS). min_spacing/density_limit steuern, wie dicht der
## Typ stehen darf; home_only-Typen sprießen nur auf ihrem Heimatboden.
## Palme (Nutzervorgabe 2026-12-11): wächst nur auf Sand, dort 50 % schneller als
## die Tanne, höchstens 3 Holz, sonst wie der Standardbaum.
## stage_scales = Modellgröße je Wachstumsstufe (dazwischen stufenlos). Seit
## 2026-12-11 (Nutzervorgabe: ausgewachsene Bäume doppelt so groß, realistischer
## neben den 1,44 m hohen Einheiten) endet jede Art bei TREE_FULL_SCALE: Nadelbaum
## 4,6 m, Laubbaum 5,0 m, Palme 5,5 m. Der Setzling bleibt klein. Ausnahme Bambus
## (Nutzervorgabe 2026-12-11): nur TREE_BAMBOO_FULL_SCALE = 1,5, also 2,9 m.
## girth (optional, sonst 1) staucht das Modell in der Breite: der Laubbaum wäre
## doppelt so groß 4,6 m breit, ein Hain damit ein geschlossenes Dach, unter dem
## keine Einheit mehr zu sehen ist; mit 0,75 bleibt er bei 3,5 m.
## variants (optional, Nutzervorgabe 2026-12-28): gleichwertige Modelle desselben Typs, nur
## Optik; welches ein Baum zeigt, entscheidet seine Kachel. Nadelbaum = Fichte oder Kiefer,
## Laubbaum = Linde oder Birke, Bambus = grüner Horst oder Goldrohrbambus, Palme = Kokos- oder
## Fächerpalme, Farn = Wurm- oder Adlerfarn (je Datei zwei Größen).
const TREE_FULL_SCALE: float = 2.0
const TREE_BAMBOO_FULL_SCALE: float = 1.5
const TREE_TYPE_PARAMS: Array[Dictionary] = [
	{ "home": "grass", "growth_home": 1.0, "growth_off": 1.0,  "repro_home": 1.0, "repro_off": 1.0,
	  "max_stage": 4, "min_spacing": 2, "density_limit": 6, "home_only": false,
	  "model": "models/trees/tree.glb",
	  "variants": ["models/trees/tree.glb", "models/trees/tree_pine.glb"],
	  "stage_scales": [0.28, 0.6, 1.05, 1.55, TREE_FULL_SCALE] },
	{ "home": "grass", "growth_home": 1.5, "growth_off": 0.75, "repro_home": 1.2, "repro_off": 0.6,
	  "max_stage": 4, "min_spacing": 2, "density_limit": 6, "home_only": false,
	  "model": "models/trees/tree_leaf.glb", "girth": 0.75,
	  "variants": ["models/trees/tree_leaf.glb", "models/trees/tree_birch.glb"],
	  "stage_scales": [0.28, 0.6, 1.05, 1.55, TREE_FULL_SCALE] },
	{ "home": "grass", "growth_home": 1.0, "growth_off": 0.0,  "repro_home": 3.0, "repro_off": 0.0,
	  "max_stage": 2, "min_spacing": 1, "density_limit": 18, "home_only": true,
	  "model": "models/trees/tree_bamboo.glb",
	  "variants": ["models/trees/tree_bamboo.glb", "models/trees/tree_bamboo_gold.glb"],
	  "stage_scales": [0.3, 0.9, TREE_BAMBOO_FULL_SCALE] },
	{ "home": "sand", "growth_home": 1.5, "growth_off": 0.0,  "repro_home": 1.0, "repro_off": 0.0,
	  "max_stage": 3, "min_spacing": 2, "density_limit": 6, "home_only": true,
	  "model": "models/trees/tree_palm.glb",
	  "variants": ["models/trees/tree_palm.glb", "models/trees/tree_palm_fan.glb"],
	  "stage_scales": [0.28, 0.75, 1.4, TREE_FULL_SCALE] },
	# Dornbusch (2026-12-21, Kampagne): wächst und vermehrt sich nicht, steht von
	# Anfang an voll da (Stufe 2 = 2 Holz). "blocks" = Zellen um die eigene, die er
	# für Wege und Bauplätze sperrt (1 = 3 x 3 Zellen, das Modell ist 2,7 m breit).
	{ "home": "grass", "growth_home": 0.0, "growth_off": 0.0,  "repro_home": 0.0, "repro_off": 0.0,
	  "max_stage": 2, "min_spacing": 1, "density_limit": 99, "home_only": true,
	  "model": "models/decor/thorn_bush.glb", "blocks": 1,
	  "stage_scales": [0.45, 0.75, 1.0] },
	# Farn (Nutzervorgabe 2026-12-22): Unterwuchs, überall außer auf Sand (auch nicht am Fuß des
	# Grasbands, der noch wie Sand aussieht: ab GroundDecor.GRASS_MIN_HEIGHT). Wächst immer
	# doppelt so schnell wie die Tanne und vermehrt sich doppelt so schnell; stehen andere
	# Bäume in der Nähe (FERN_TREE_RADIUS), halbiert sich die Chance (FERN_TREE_FACTOR).
	# Nur die höchste Stufe trägt Holz, und zwar eins ("yields"). "undergrowth": zählt nicht
	# als Wald (TreeResource.is_undergrowth), nimmt also den Bäumen weder Platz noch
	# Vermehrung und hat eine eigene Obergrenze (FERN_CAP_FACTOR).
	{ "home": "not_sand", "growth_home": 2.0, "growth_off": 0.0, "repro_home": 2.0, "repro_off": 0.0,
	  "max_stage": 4, "min_spacing": 1, "density_limit": 6, "home_only": true,
	  "model": "models/decor/ferns.glb", "undergrowth": true, "yields": [0, 0, 0, 0, 1],
	  "variants": ["models/decor/ferns.glb", "models/decor/ferns_bracken.glb"],
	  "stage_scales": [0.3, 0.5, 0.75, 1.0, 1.25] },
	# Magische Dornen (Nutzervorgabe 2026-12-24, Mission I.5): sperren wie der Dornbusch, geben
	# kein Holz und lassen sich nicht roden. "ram_only": nur die Flamme einer Feuerramme schadet
	# ihnen, jeder Flammenstoß nimmt eine Stufe, der Stoß auf Stufe 0 entzündet den Busch
	# (Stufe 2 = drei Stöße). Feuer, Blitz, Lava, Wirbelsturm, Bolzen, Golems: keine Wirkung.
	{ "home": "grass", "growth_home": 0.0, "growth_off": 0.0,  "repro_home": 0.0, "repro_off": 0.0,
	  "max_stage": 2, "min_spacing": 1, "density_limit": 99, "home_only": true,
	  "model": "models/decor/magic_thorn_bush.glb", "blocks": 1, "ram_only": true,
	  "yields": [0, 0, 0],
	  "stage_scales": [0.7, 0.85, 1.0] },
]
## Feuerramme auf Dornen (Rechtsklick, Nutzervorgabe 2026-12-24): sie brennt alle Büsche im
## Umkreis dieser Meter um den angeklickten nieder, den nächsten zuerst. 5 m = eine Bresche
## durch einen drei Büsche tiefen Ring.
const FIRERAM_THORN_CLEAR_RADIUS: float = 5.0
## Farn: Umkreis in Zellen (Quadrat), in dem ein anderer Baum die Vermehrung hemmt, und der
## Faktor darauf.
const FERN_TREE_RADIUS: int = 5
const FERN_TREE_FACTOR: float = 0.5
## Farn ohne Mutterfarn (Nutzervorgabe 2026-12-28): auf den Farnflächen der Karte
## (MapFlora.share) keimt auf jeder freien, passenden Zelle im Mittel alle so viele Sekunden
## ein Farn: Insel (960 solche Zellen) rund einer alle 90 s, Seenland drei, Kontinent dreizehn
## je Minute. Es gelten dieselben Bedingungen
## wie für Sprosse (Boden, Abstand, Dichte, Obergrenze, FERN_TREE_FACTOR neben Bäumen, Regen,
## Baumwachstum).
const FERN_WILD_SECONDS_PER_CELL: float = 90000.0
## Obergrenze der wilden Bäume auf den Skirmish-Karten (Nutzervorgabe 2026-12-22) nach
## Kartengröße: klein (144), mittel (288), riesig (432). Vorher überall 1000: die großen
## Karten waren damit nach 10 min bei 1-2 % der Fläche am Ende, die Insel hört von selbst
## bei 970 auf (9 %). Kampagnenwelten bleiben vorerst bei TreeManager.MAX_TREES, dort sind
## die Zahlen ein Richtwert.
const TREE_MAX_SMALL: int = 1000
const TREE_MAX_MEDIUM: int = 4000
const TREE_MAX_HUGE: int = 8000
## Auf mittleren und riesigen Karten gilt die Obergrenze anteilig je Feld dieser Kantenlänge
## (Zellen), nach dessen begehbarer Fläche: Wald wächst dort nach, wo er fehlt, und kein
## Hain nimmt dem Rest der Karte den Platz.
const TREE_REGION_CELLS: int = 72
## Obergrenze der Farne = Wurzel der Baumobergrenze mal diesem Faktor (Nutzervorgabe
## 2026-12-22): 474 / 949 / 1342. Sie zählt neben der der Bäume.
const FERN_CAP_FACTOR: float = 15.0
## So lange brauchen Arbeiter für einen Farn ohne Holz auf dem Bauplatz (s).
const FERN_CLEAR_TIME: float = 0.8
## Startbestand (Map-Gen): Typ-Anteile der Wildverteilung auf Gras-Zellen
## (Fels bleibt immer Standard) plus reine Laub-/Bambus-Haine. Auf Sand-Zellen
## ist der Anteil TREE_PALM_SHARE eine Palme, der Rest Standard; dazu kleine
## Palmengruppen am Strand (TREE_PALM_GROVE_*).
const TREE_LEAF_SHARE: float = 0.20
const TREE_BAMBOO_SHARE: float = 0.10
const TREE_PALM_SHARE: float = 0.75
const TREE_PALM_GROVES_PER_STANDARD_MAP: int = 3   # Palmengruppen je Standardkarte
const TREE_PALM_GROVE_TREES_MIN: int = 3
const TREE_PALM_GROVE_TREES_MAX: int = 6
const TREE_PALM_GROVE_RADIUS: int = 4
const TREE_GROVES_PER_STANDARD_MAP: int = 3   # Haine je Standardkarte (skaliert wie TREE_COUNT)
## Holz-Zuschlag beim Start auf KLEINEN Karten (10h, Nutzervorgabe): dort liegen die
## Basen eng zusammen, jeder Stamm hat also weniger Wald für sich. Der Zuschlag gilt
## für Bäume UND Haine, damit sich das Verhältnis der Baumarten nicht verschiebt.
const SMALL_MAP_WOOD_BONUS: float = 1.2
## Bis zu dieser Kantenlänge gilt eine Karte als klein (Insel und Plateau: 144;
## Seenland, Flusstal, Große Insel: 288; Kontinent, Inselreich, Vier Rampen: 432). Folgt der Standardkarte, NICHT `TerrainData.SIZE`
## — das ist seit Phase 10j nur noch die Default-/Testgröße (128).
const SMALL_MAP_MAX_SIZE: int = MapGenerator.STANDARD_SIZE
const TREE_GROVE_TREES_MIN: int = 8
const TREE_GROVE_TREES_MAX: int = 14
const TREE_GROVE_RADIUS: int = 6

# --- Flächen-Holzernte (Taste B) ---
## Kleinere Ziehflächen gelten als Fehlklick; größere werden um ihren
## Mittelpunkt geklemmt (ein Ganzkarten-Zug darf keinen absurden Dauerauftrag
## erzeugen).
const HARVEST_AREA_MIN_SIDE: float = 2.0
const HARVEST_AREA_MAX_SIDE: float = 80.0
## Bestätigungs-Blinken um beauftragte Bäume: zweimal an/aus.
const TREE_MARK_BLINKS: int = 2
const TREE_MARK_BLINK_TIME: float = 0.18
## Innerhalb dieses Radius wird ein Holzlager dem nächsten Gebäude vorgezogen.
const HARVEST_DEPOT_PREFER_RADIUS: float = 40.0

# =============================================================================
# KI (Skirmish-Gegner, Phase 10e)
# =============================================================================
# Nur Balance-Werte. Rein mechanische Zahlen (Tickrate, Zauber-Heuristik,
# Cache-Lebensdauern) bleiben als lokale Konstanten im AIController.

# --- Wirtschaft / Holzlogistik ---
## Bodensatz an Braves, die nie ins Training gehen, plus ein Anteil des Stammes:
## ein 300-Seelen-Stamm braucht mehr als die alten fixen 8 Arbeiter.
const AI_MIN_ECONOMY_BRAVES: int = 8
const AI_ECONOMY_BRAVE_SHARE: float = 0.35
## Fäll-Trupps: Größe, Braves je Trupp und Deckel. Unter AI_BRAVES_PER_WOOD_CREW
## Braves gibt es GAR keinen Trupp — das Frühspiel bleibt damit unverändert.
const AI_WOOD_CREW_SIZE: int = 6
## 10h Teil 3: 12 -> 9 und 4 -> 6. Nutzerwunsch "am besten ist es, Leute direkt zum
## Holz holen zu schicken" — der erste Trupp faellt damit frueher und die Truppzahl
## skaliert schneller mit dem Stamm.
const AI_BRAVES_PER_WOOD_CREW: int = 9
const AI_MAX_WOOD_CREWS: int = 6
## Die Holzlogistik läuft nur auf jedem n-ten KI-Tick (Hain-Suche ist teuer).
const AI_WOOD_TICK_INTERVAL: int = 3
const AI_WOOD_GROVE_TTL_TICKS: int = 30
## Ab dieser Entfernung des Hains von der Basis lohnt ein vorgeschobenes Lager.
const AI_FORWARD_DEPOT_DISTANCE: float = 35.0
## Eskorten für blockierte Baustellen je Holz-Tick (jede kostet eine Hain-Suche).
const AI_STALLED_ESCORTS_PER_TICK: int = 2
const AI_BRAVES_PER_FORESTER: int = 25
const AI_MAX_FORESTERS: int = 4
## Ab so vielen Braves füllt die KI ihre Förstereien über die alten 2 hinaus auf.
const AI_FORESTER_WORKER_STEP: int = 30

# --- Bautrupps (10g Teil 1) ---
## Vor 10g wies die KI Baustellen NIE Arbeiter zu: sie verliess sich ganz auf
## BuildingManager._recruit_workers (nur idle Braves im 30-m-Umkreis), waehrend
## Bauplaetze bis AI_PLOT_SEARCH_RADIUS Zellen draussen liegen und Training,
## Faell-Trupps und Werkstaetten den Idle-Pool vorher leerten.
## Eine Hand je so vielen Planierzellen: Planieren ist Zellarbeit
## (Building.claim_flatten_cell), Aufbauen nicht (BUILD_RATE 0.2/s = 5 Arbeitersek.).
const AI_FLATTEN_CELLS_PER_WORKER: int = 6
## Trupp-Grenzen je Baustelle. AI_SITE_WORKERS_MAX liegt BEWUSST unter
## Building.MAX_WORKERS (10): die freien Plaetze bleiben dem passiven
## Rekrutierer, damit sich beide Systeme nicht verdraengen.
const AI_SITE_WORKERS_MIN: int = 2
const AI_SITE_WORKERS_MAX: int = 8
## Nach dem Fundament zaehlt nur Holznachschub: ein Traeger mehr je so vielen
## fehlenden Holz (Brave.CARRY_CAPACITY, seit 2026-12-20 2 je Fuhre).
const AI_WOOD_PER_EXTRA_BUILDER: int = 6
const AI_SITE_WORKERS_BUILD_MAX: int = 5
## Ab so vielen Arbeitern gilt eine Baustelle als versorgt (Tor fuer eine NEUE).
const AI_SITE_SUPPLIED_WORKERS: int = 2
## Anteil der Braves, der maximal ans Bauen gebunden wird, plus Bodensatz.
## Geklemmt auf AIState.min_economy_braves(population) — Bauen teilt die
## Wirtschaftsmannschaft auf, es frisst nicht den Armee-Anteil.
const AI_BUILDER_BRAVE_SHARE: float = 0.40
const AI_MIN_BUILDER_BRAVES: int = 4
## Baustellen, die pro Tick neu bestueckt werden (Befehls-Churn + take_idle_for).
const AI_SITES_STAFFED_PER_TICK: int = 3
## Braves werden nur aus diesem Umkreis einer Baustelle gezogen. AUSNAHME: eine
## Baustelle mit NULL Arbeitern bekommt ihre Mindestbesatzung aus beliebiger
## Entfernung — "gar niemand" ist der gemeldete Fehler.
const AI_BUILDER_WALK_RADIUS: float = 80.0
## Ticks, die eine unversorgte Baustelle das Tor blockieren darf
## (Verklemmungsschutz), und Sperrfrist nach einem order_build ohne Zuweisung.
const AI_SITE_SUPPLY_GRACE_TICKS: int = 30
const AI_SITE_RETRY_TICKS: int = 10

# --- Bau / Skalierung ---
## Eine parallele Baustelle je AI_BRAVES_PER_SITE Braves, gedeckelt.
## ACHTUNG: der Divisor ist in test_build_tick_places_construction_site
## festgenagelt (10 Braves = 1 Baustelle, 20 = 2).
const AI_BRAVES_PER_SITE: int = 8
const AI_MAX_PARALLEL_SITES: int = 8
## Ringsuche für Bauplätze: Mindestabstand zum Anker (Gebäude kleben nicht mehr
## am Anker) bis Suchradius, plus Freihaltung um jeden Grundriss.
const AI_PLOT_MIN_RADIUS: int = 3
const AI_PLOT_SEARCH_RADIUS: int = 40
const AI_PLOT_SPACING: int = 2
## Gemeinsames Zellbudget für EINEN _find_plot-Aufruf (alle Anker + Relax-Pass).
## Vor 10e galten 800 Zellen PRO Sweep bei zwei Sweeps (theoretisch 1600); jetzt
## sind 800 die harte Obergrenze für die ganze Suche. Auf Seekarten laufen die
## Sweeps durch viele Wasserzellen, die `can_place_at` verwerfen ohne den
## Aufgabe-Zähler zu erhöhen — dort ist dieses Budget das einzige, was greift.
const AI_MAX_PLOT_SCAN_CELLS: int = 800
## 10f: Hütten sind viel kleiner (10 statt 40 Plätze), der alte Deckel von 30
## hätte den Stamm bei 300 Plätzen abgeschnürt. 60 Hütten sind im Vollausbau
## 2700 Plätze, ohne jeden Ausbau immer noch 600.
const AI_MAX_HUTS: int = 60
## Der Wohnraumdruck-Zweig darf nicht alle Baustellen-Slots mit Hütten füllen.
## 10f: eine Baustelle mehr, weil die kleinen Hütten schneller nachwachsen müssen.
const AI_MAX_HUT_SITES: int = 3
const AI_BRAVES_PER_WORKSHOP: int = 30
## Ab so vielen Anhängern zieht die KI die ERSTE Werkstatt jeder Art (Katapult, Feuerramme,
## Luftschiffwerft) vor die Lager-Skalierung (Nutzermeldung 2026-12-05: nie Zeppeline). Die
## Werft stand ganz am Ende der Bauordnung, hinter Hütten, Lagern, Förstern, Regalen,
## Werkstätten und Türmen — eine wachsende KI kam dort nie an (gemessen: 0 Werften in 20 min,
## auch nicht bei fast 1000 Anhängern).
const AI_FIRST_SHOPS_POP: int = 100
const AI_MAX_SHOPS_PER_KIND: int = 4
## Zusätzlicher Fahrzeug-Slot je so vielen Braves.
const AI_BRAVES_PER_VEHICLE_SLOT: int = 40
## Siedlungsanker (Basis + Hüttencluster + vorgeschobene Lager).
const AI_SETTLEMENT_TTL_TICKS: int = 60
const AI_SETTLEMENT_CLUSTER_RADIUS: int = 16
const AI_MAX_SETTLEMENT_ANCHORS: int = 4
## Trainingsschub: skaliert mit der Bravezahl.
const AI_TRAIN_BATCH_MIN: int = 3
const AI_TRAIN_BATCH_MAX: int = 12
const AI_BRAVES_PER_TRAIN_BATCH: int = 20
## Bauordnung (in AIState.next_building_kind gebraucht, deshalb hier statt im
## Controller — AIState darf nicht auf den Controller zurückgreifen).
## 10g: 0,8 -> 0,7, plus der ABSOLUTE Zweitauslöser darunter. Eine reine
## Prozentschwelle versagt bei den kleinen 10f-Hütten (80 % von 10 Plätzen = 8),
## und die Ausbaustufen lassen die Kapazität der Bevölkerung vorauslaufen — dann
## feuerte der Zweig gar nicht und die KI baute Werkstätten statt Hütten.
const AI_HOUSING_PRESSURE: float = 0.7
## Freie Wohnplätze, unter denen die KI unabhängig vom Prozentdruck eine Hütte
## plant.
const AI_MIN_HOUSING_HEADROOM: int = 12
const AI_TARGET_WATCHTOWERS: int = 2
## Bretter (Paket 2, 2026-12-20): ein Saegewerk je KI, sobald die Ausbildungshalle steht
## und der Stamm AI_FIRST_SHOPS_POP erreicht hat.
const AI_TARGET_SAWMILLS: int = 1
## Verstaerkte Wachtuerme zusaetzlich zu den normalen, sobald das Saegewerk steht und
## genug Bretter auf Lager liegen (REINFORCED_WATCHTOWER_BOARD_COST).
const AI_TARGET_REINFORCED_WATCHTOWERS: int = 2
## Ohne Bretter-Baustelle saegt das KI-Saegewerk nur bis zu diesem Vorrat (spart Holz).
const AI_SAWMILL_BOARD_RESERVE: int = 8
## Paket 3 (2026-12-20 nachts): eine Dampfmaschinenhalle je KI, sobald das Saegewerk
## steht und die 15 Bretter dafuer auf Lager liegen.
const AI_TARGET_STEAM_FACTORIES: int = 1
## Eine Tierzucht je KI, sobald die Foersterei steht und der Stamm AI_FIRST_SHOPS_POP hat.
const AI_TARGET_ANIMAL_FARMS: int = 1
## Ein Naturhain je KI (Nutzervorgabe 2026-12-29), in der Farmlinie direkt hinter der Tierzucht.
const AI_TARGET_NATURE_GROVES: int = 1
## Weitere Naturhaine nur bei Bedarf (Nutzervorgabe 2026-12-29), hoechstens so viele: einer dazu,
## wenn alle Haine AI_CAMP_BACKLOG_TICKS lang arbeiten und den Hirschkriegern trotzdem mehr als
## AI_GROVE_LAG je Hain (eine Minute Ausbildung) zu ihrem Anteil fehlen. Die volle Schlange der
## anderen Lager taugt hier nicht als Zeichen: der Hain nimmt Paare, seine Schlange pendelt.
const AI_MAX_NATURE_GROVES: int = 3
const AI_GROVE_LAG: int = 10
## Anteil der Hirschkrieger am KRIEGERanteil (Krieger + Hirschkrieger), solange ein benutzbarer
## Naturhain steht; ohne ihn bildet die KI nur Krieger aus.
const AI_STAG_WARRIOR_SHARE: float = 0.5
## Wartet am Naturhain ein Brave allein, schickt die KI sofort einen zweiten nach. Ohne
## ueberzaehlige Braves erst nach so vielen KI-Takten, dann auch aus der Wirtschaft.
const AI_GROVE_LONE_TICKS: int = 15
## AI_HUTS_PER_EXTRA_CAMP ist in 10g entfallen: die Lagerzahl kommt jetzt aus dem
## BRAVESTROM (AIState.camp_targets), nicht aus der Hüttenzahl — ein Lager bildet
## eine Einheit auf einmal aus, der Durchsatz ist also das Maß.
## 4 -> 6 (Nutzervorgabe 2026-11-23: lieber mehr Ausbildungsgebaeude als lange
## Schlangen; zusammen mit AI_TRAIN_QUEUE_PER_CAMP).
const AI_MAX_CAMPS_PER_KIND: int = 6
## Hoechstens so viele Braves stellt die KI an EIN Ausbildungsgebaeude an (wartend +
## drinnen, Nutzervorgabe 2026-11-23: die Schlangen waren viel zu lang). Gilt auch fuer
## die Braves, die eine Huette per Sammelpunkt in die Schlange schickt
## (TrainingBuilding.queue_limit).
const AI_TRAIN_QUEUE_PER_CAMP: int = 6
## Stehen ALLE fertigen Lager einer Art so viele KI-Takte am Schlangenlimit (und ist
## keines dieser Art im Bau), plant die KI ein weiteres (AIState.missing_camp_kind).
const AI_CAMP_BACKLOG_TICKS: int = 15

# --- Ausbildungs-Routing über Hütten-Rally-Points (10g) ---
## Anteil der Hütten, deren Rally Point auf einem Ausbildungszentrum liegt: deren
## frische Braves gehen direkt in die Warteschlange, ohne Idle-Umweg und ohne
## Kommando pro Brave. MUSS unter 1,0 bleiben — zeigen ALLE Hütten auf Lager, hat
## der Stamm keine freien Braves mehr (keine Bauarbeiter, keine Holztrupps, keine
## Werkstattbesatzung) und die Wirtschaft stirbt ohne Fehlermeldung.
const AI_TRAINING_HUT_SHARE_BUILD: float = 0.25
const AI_TRAINING_HUT_SHARE_ARMY: float = 0.60
## Bei genügend Arbeitskräften mehr Nachwuchs direkt ausbilden, besonders
## wenn die nächste Welle noch nicht steht.
const AI_TRAINING_SURPLUS_BUILD: float = 0.60
const AI_TRAINING_SURPLUS_ARMY: float = 0.90
## Bei langen Anmarschwegen zuerst die Hauswache aufstellen, danach bis
## zu dieser Bevölkerung mit den normalen Anteilen weiter ausbilden.
const AI_DISTANT_BASE: float = 150.0
const AI_DISTANT_BUILDUP_POP: int = 120
## Die Zuordnung ist träge: ein wandernder Rally Point schickt den Bravestrom
## zwischen den Lagern hin und her.
const AI_HUT_RALLY_TICK_INTERVAL: int = 10

# --- Armee-Mix ---
## Mehr Prediger (0,20 -> 0,30); die gleichzeitige Anhebung der Feuerkrieger ist
## beabsichtigt — sie sind der Konter gegen eine gegnerische Prediger-Masse.
const AI_ARMY_SHARE_WARRIOR: float = 0.40
const AI_ARMY_SHARE_FIREWARRIOR: float = 0.30
const AI_ARMY_SHARE_PREACHER: float = 0.30

## Skirmish, indexed by MatchConfig.Difficulty (Leicht, Mittel, Schwer).
## Seconds at the regular 1 Hz decision rate. Defence stays available throughout.
const AI_FIRST_ATTACK_TICKS: Array[int] = [300, 150, 0]
const AI_REGROUP_TICKS: Array[int] = [90, 45, 0]
const AI_CAST_INTERVAL: Array[int] = [5, 2, 1]
const AI_TRAINING_RESERVE: Array[float] = [0.70, 0.55, 0.0]
const AI_TRAINING_RALLY_FACTOR: Array[float] = [0.35, 0.65, 1.0]
const AI_SITE_INTERVAL: Array[int] = [8, 4, 1]
## Raise a golem at home only on an established ritual branch.
const AI_GOLEM_RAISE_HEIGHT: Array[float] = [0.0, 15.0, 30.0]
const AI_GOLEM_RAISE_MIN_POP: int = 120
const AI_GOLEM_RAISE_SPARE: int = 6
const AI_GOLEM_RAISE_QUEUE: int = 5
const AI_GOLEM_RAISE_STALL_TICKS: int = 60
const AI_GOLEM_RAISE_LIFE_RESERVE: float = 75.0

# --- KI: Schamaninnen-Schicht (Phase 10n Schritt 6, AIPersonality.apply_shaman) ---
## Verschiebung im Armee-Mix je Bonus: Werwölfin +0,1 Krieger (zulasten der
## Feuerkrieger), Lamia je +0,1 Prediger und Feuerkrieger (zulasten der Krieger).
const AI_SHAMAN_SHARE_SHIFT: float = 0.10
## Kein Anteil fällt darunter, jede Art wird weiter ausgebildet.
const AI_SHAMAN_SHARE_MIN: float = 0.10
## Fuchsmagierin: zweite Ritualkammer ab dieser Bevölkerung.
const AI_RITUAL_SECOND_POP: int = 120
## Zaubersperre (Nutzervorgabe 2026-12-20): die Golemzauber laden nur mit fertiger Ritualkammer.
## Jede KI ohne Fuchsmagierin baut deshalb so viele Kammern als Schlüssel (opfert aber nicht).
const AI_GOLEM_KEY_CHAMBERS: int = 1
## Jagd der KI (plans/10p Stufe 5, AIController._tick_hunt): alle AI_HUNT_TICK_INTERVAL KI-Ticks
## schickt sie je einen Brave auf ein Tier in AI_HUNT_RADIUS m um ihren Reinkarnationsplatz,
## hoechstens AI_HUNT_MAX_HUNTERS zugleich, solange AI_HUNT_MIN_UNCOVERED Huettenleute ohne
## Fleisch sind. Jedem Rudel laesst sie AI_HUNT_HERD_KEEP erwachsene Tiere. Kein Tier mit einem
## gesehenen Feind in AI_HUNT_ENEMY_RADIUS; ohne Beute nach AI_HUNT_TIMEOUT_TICKS bricht sie ab.
const AI_HUNT_TICK_INTERVAL: int = 5
const AI_HUNT_RADIUS: float = 60.0
const AI_HUNT_MAX_HUNTERS: int = 3
const AI_HUNT_MIN_UNCOVERED: int = 5
const AI_HUNT_HERD_KEEP: int = 2
const AI_HUNT_ENEMY_RADIUS: float = 20.0
const AI_HUNT_TIMEOUT_TICKS: int = 60
## Opfer in der Schlange je Ritualkammer (einschließlich des laufenden).
const AI_RITUAL_QUEUE_PER_CHAMBER: int = 2
## Höchstens so viele Braves schickt der Opfertakt je KI-Tick los.
const AI_RITUAL_BATCH: int = 2
## Wohnraum gilt als voll, wenn höchstens so viele Plätze frei sind: dann wachsen
## die Hütten nach, und das Opfer kostet den Stamm fast nichts.
const AI_RITUAL_HOUSING_FULL_HEADROOM: int = 2
## Ausbaulinien der KI (Nutzervorgabe 2026-12-21): Dampf (Saegewerk + Dampfmaschinenhalle), Farm
## (Tierzucht) und Ritual (Opfern fuer Golemin-Kills und die Engelsgolemin). Jede Persoenlichkeit hat ihre
## Reihenfolge (AIPersonality.tech_order); die erste Linie startet bei der ersten Bevoelkerung, die zweite
## bei der zweiten, die dritte bei der dritten. Die Kammer als Golem-Schluessel (AI_GOLEM_KEY_CHAMBERS)
## baut jede KI unabhaengig davon frueh.
const AI_TECH_BRANCH_POPS: Array[int] = [100, 150, 200]
## Ab hier bekommt die Hauptlinie (die erste der Reihenfolge) ein zweites Gebaeude: zweite
## Dampfmaschinenhalle mit zweitem Saegewerk, zweite Tierzucht oder zweite Ritualkammer.
const AI_TECH_LEAD_EXTRA_POP: int = 260
## Hoechstens so viele Engelsgolemins haelt eine KI zugleich (sie wachsen nur durch Opfer).
const AI_ANGEL_MAX: int = 1

# --- KI: Arena-Enge und zwei Baumuster (10g Teil 5) ---
## Neuberechnung des Basisabstands (ein Durchlauf ueber ALLE Gebaeude).
const AI_ARENA_TTL_TICKS: int = 60
## Unter diesem Abstand zur naechsten FEINDLICHEN Basis (Zellen = Meter) gilt die
## Arena als ENG. MapGenerator._circle_anchors setzt die Anker auf einen Kreis mit
## Radius 0,2 * size: Insel 144 mit 4 Staemmen 40,7 · mit 3 Staemmen 49,9 · mit 2
## Staemmen 57,6 · Plateau 144 (Eckanker, benachbart) 80 · Seenland/Bergpass 288
## deutlich mehr (162 bzw. 104).
## In Phase 10j mit den Kartenkanten mitskaliert (60 → 68 = 60 · 1,128), damit
## JEDE Karte ihre heutige Einstufung behaelt — das ist eine Kante, kein Regler:
## ein Umschlag aendert Suchradius (18↔40), Siedlungsanker (2↔4), Waechtertuerme
## (3↔2), Wellengroesse (8↔12) und Trainingsschwelle (12↔16) auf einen Schlag.
const AI_CRAMPED_ARENA: float = 68.0
## Verteidigungsradius relativ zum Basisabstand statt fixer 32 m: auf der Insel
## lagen die Nachbarbasen IM alten Radius, wodurch _detect_threat dauerhaft feuerte
## — Holzwirtschaft aus, nie ein echter Angriff, alle Braves als Miliz.
const AI_DEFEND_RADIUS_FACTOR: float = 0.35
const AI_DEFEND_RADIUS_MIN: float = 14.0
const AI_DEFEND_RADIUS_MAX: float = 32.0
## So viele Gegner braucht es, damit die Wirtschaft aussetzt bzw. eine laufende
## Angriffswelle zurueckgerufen wird. Ein einzelner Spaeher darf beides nicht.
const AI_ECONOMY_HALT_ENEMIES: int = 3
const AI_ATTACK_ABORT_ENEMIES: int = 5
## Miliz: Anteil des Idle-Pools (mindestens aber einer, solange einer idle ist —
## ein Raeuber IM Dorf muss auch von einem Fuenf-Brave-Stamm beantwortet werden).
const AI_MILITIA_MAX_SHARE: float = 0.5
## Kompaktes Baumuster (enge Arena) gegen die offenen Werte weiter oben.
const AI_PLOT_SEARCH_RADIUS_CRAMPED: int = 18
const AI_MAX_SETTLEMENT_ANCHORS_CRAMPED: int = 2
const AI_TARGET_WATCHTOWERS_CRAMPED: int = 3
const AI_ARMY_ATTACK_SIZE_CRAMPED: int = 8
const AI_POP_FOR_TRAIN_CRAMPED: int = 12

# --- KI: Bauplatz-Absicherung (10g Teil 2) ---
## Ticks, die eine als unerreichbar erkannte Zelle gesperrt bleibt. NICHT ewig wie
## vor 10g: eine Landbruecke kann sie spaeter anschliessen, und ein Sitzungs-Bann
## machte die KI dafuer blind.
const AI_PLOT_BAN_TICKS: int = 300
## So viele Ticks laesst die Bauleiter eine Gebaeudeart aus, fuer die gerade kein Bauplatz zu
## finden war (2026-12-29). Vorher fragte sie alle 5 Ticks wieder dieselbe Sprosse ab, und alles
## dahinter (Saegewerk, Tierzucht, Naturhain, weitere Lager) wurde nie gebaut.
const AI_NO_PLOT_HOLD_TICKS: int = 40
## So viele vergebliche Suchen in Folge braucht es dafuer: eine Suche schafft nur einen Teil der
## Ringe und macht beim naechsten Mal dort weiter (AIController._ring_start).
const AI_NO_PLOT_TRIES: int = 4
## Abstand im Anti-Aushunger-Durchgang: EIN Ring Luft statt gar keiner. Der
## Unterschied zwischen "eng gebaut" und "Eingang zugemauert".
const AI_PLOT_SPACING_RELAXED: int = 1
## Intervall (Ticks) der Nachkontrolle bestehender Baustellen und Strikes, bis eine
## als abgeschnitten gilt: Insel-Labels duerfen bis NavGrid.ISLAND_REFRESH_MS
## veralten, und eine wachsende Landbruecke braucht mehrere Ticks.
const AI_SITE_GUARD_INTERVAL: int = 5
const AI_SITE_GUARD_STRIKES: int = 2

# --- KI: Fahrzeug-Besatzung (10g Teil 3) ---
## Zielbesatzung = min_fire_crew + dieser Bonus (die Nachladezeit skaliert mit der
## Besatzung), geklemmt auf min_move_crew..max_crew.
const AI_VEHICLE_EXTRA_CREW: int = 1
## Hoechstens dieser Anteil der Armee darf gleichzeitig in Fahrzeugen sitzen.
const AI_VEHICLE_ARMY_CREW_SHARE: float = 0.25
## Braves bemannen Fahrzeuge nur bei echtem Ueberschuss ueber die
## Wirtschaftsreserve oder wenn es kaum Militaer gibt (Nutzerregel).
const AI_VEHICLE_BRAVE_SURPLUS: int = 12
const AI_VEHICLE_MILITARY_SCARCE: int = 6
## Fahrzeuge, die pro Tick aufgefuellt werden (Blockierer haben immer Vorrang).
const AI_VEHICLES_PER_TICK: int = 3
## Sammelpunkt-Abstand vor der Werkstatt; MUSS ueber Workshop.EXIT_CLEAR_RADIUS + 0.5
## liegen, sonst verwirft _dispatch_point ihn.
const AI_VEHICLE_MUSTER_DISTANCE: float = 12.0

# --- KI: Holznachschub und Werkstatt-Regal (10g Teil 4) ---
const AI_SUPPLY_BRAVES_PER_TARGET: int = 3
## 3 -> 4 (Nutzervorgabe 2026-11-23): Nachschubtrupps fahren jetzt auch fuer jede
## Baustelle, deren Holz noch fehlt, solange es irgendwo einen Vorrat gibt, den ihre
## Bauarbeiter selbst nie holen (Holzstation oder Stapel weiter als
## Brave.PILE_PREFER_RADIUS) - nicht mehr nur fuer blockierte Baustellen.
const AI_MAX_SUPPLY_CREWS: int = 4
## Werkstaetten, die pro Holz-Tick die EXAKTE Pruefung bezahlen (ein Stapel-Scan) —
## Round-Robin ueber die Ticks. Workshop.wants_more_stock_wood kostet
## O(Stapel x Gebaeude) und darf von der KI NIE aufgerufen werden.
const AI_SHOP_SUPPLY_PER_TICK: int = 2
## So viele Holz-Ticks bleibt eine Werkstatt sich selbst ueberlassen, bevor die KI
## Braves schickt: sonst kaempft der Nachschub gegen ihre eigenen Holzholer.
const AI_SHOP_SUPPLY_PATIENCE_TICKS: int = 3
## Holzregal an der Werkstatt. Die Obergrenze MUSS unter Building.ABSORB_RADIUS
## (5,0) bleiben, sonst zaehlt das Regal nicht als Bestand der Werkstatt.
const AI_SHOP_RACK_MIN_DIST: float = 2.0
const AI_SHOP_RACK_MAX_DIST: float = 4.5
## Seitlicher Mindestabstand zur Eingangsnormalen: ein 1x1-Regal direkt vor dem Tor
## wuerde das fertige Fahrzeug einsperren und exit_blocked dauerhaft machen — es
## wuerde also den Teil-3-Fehler VERURSACHEN.
const AI_SHOP_RACK_SIDE_CLEAR: float = 2.5
const AI_SHOP_RACK_SCAN_RINGS: int = 3
const AI_MAX_SHOP_RACKS: int = 3

# --- Trageverhalten (10h) ---
## Haelt ein Brave Holz OHNE Ablege-Befehl so lange, laesst er es an Ort und Stelle
## fallen (Nutzerentscheidung). Bei Nahkampf und Tod faellt es sofort.
const BRAVE_CARRY_HOLD_TIMEOUT: float = 30.0
## Rechtsklick mit vielen Braves auf einen Stapel (Nutzerreport 2026-12-21): ein Stapel
## traegt hoechstens WoodPile.MAX_AMOUNT (5) Holz, also 3 Ladungen. Die uebrigen Braves
## nehmen die Nachbarstapel in diesem Umkreis um den geklickten Stapel
## (TribeCommands.order_pickup), und wer einen leer gewordenen Stapel erreicht, nimmt
## den naechsten in diesem Umkreis um sich selbst (Brave._tick_pickup).
const PILE_PICKUP_SPREAD_RADIUS: float = 8.0

# --- KI: Regale an den Huetten (10h Teil 2) ---
## Ein Regal im Absorptionsradius einer Huette finanziert ihre Ausbaustufen mit NULL
## KI-Befehlen: Building._tick_upgrade_absorb holt das Holz selbst.
const AI_MAX_HUT_RACKS: int = 4
## Mindestbestand eines Huetten-Regals: genau ein Ausbau.
const AI_HUT_RACK_STOCK: int = HUT_UPGRADE_WOOD_COST

# --- KI: Golems (Nutzervorgabe 2026-11-21, scripts/ai/ai_golems.gd) ---
## Die KI hat alle drei Golemzauber. Sie beschwoert, wenn ihre Schamanin vor einem Feindgebaeude
## steht, in einem grossen Gefecht (mindestens AI_GOLEM_SUMMON_MIN_ENEMIES Feinde im Zauberradius)
## oder als Antwort auf einen feindlichen Golem — hoechstens AI_GOLEM_MAX eigene Golems gleichzeitig.
const AI_GOLEM_MAX: int = 3
const AI_GOLEM_SUMMON_MIN_ENEMIES: int = 6
## So viel Leben zaehlt als EINE Einheit, wenn die KI Golems wiegt: ein feindlicher Golem zaehlt in
## der Bedrohung (und der Verteidigungsrechnung) Leben / AI_GOLEM_POWER_HP Gegner, ein eigener in der
## Armee (Wellengroesse) ebenso viele Kaempfer — vorher zaehlte jeder Golem als ein Mann.
const AI_GOLEM_POWER_HP: float = 80.0
## Blitz zuerst (Nutzervorgabe 2026-12-05): ist ein feindlicher Golem mit mindestens so viel Leben im
## eigenen Gebiet (Bedrohung), laedt die KI AI_LIGHTNING_PRIORITY_TICKS Takte lang nur Blitz, bis er
## voll ist. Ein kleiner Golem ist keine grosse Bedrohung; 800 = ein frisch beschworener Golem.
const AI_LIGHTNING_PRIORITY_GOLEM_HP: int = 800
const AI_LIGHTNING_PRIORITY_TICKS: int = 120
## Sitzen (ab GOLEM_SIT_MIN_HEIGHT): ein KI-Golem setzt sich, wenn mindestens AI_GOLEM_SIT_MIN_ENEMIES
## Feinde in Reichweite seiner Sitzangriffe stehen, und steht wieder auf, wenn AI_GOLEM_STAND_TICKS
## KI-Takte (je 1 s) lang keiner mehr darin steht.
const AI_GOLEM_SIT_MIN_ENEMIES: int = 8
const AI_GOLEM_STAND_TICKS: int = 6
## Rueckzug (Nutzervorgabe 2026-11-23: "auch mal einen Golem zurueckziehen, wenn er zu sterben droht"): faellt
## ein KI-Golem unter AI_GOLEM_RETREAT_HP_SHARE seines Lebens, waehrend er weiter als der Verteidigungsradius
## von der Basis steht, marschiert er heim (ohne sich zu wehren); ab AI_GOLEM_RETURN_HP_SHARE ist er wieder dabei.
const AI_GOLEM_RETREAT_HP_SHARE: float = 0.3
const AI_GOLEM_RETURN_HP_SHARE: float = 0.8
## Genesisgolem (Nutzervorgabe 2026-11-23): er zieht mit der Angriffswelle, wenn daheim keine Bedrohung ist,
## er mindestens AI_GENESIS_ATTACK_HP_SHARE seines Lebens hat und kein Holz ausliefert. Untaetig faellt er
## Holz nahe der Basis und liefert es an Baustellen, die welches brauchen, sobald er AI_GENESIS_DELIVER_MIN
## traegt (oder so viel, wie die Baustelle noch braucht, oder er nicht mehr faellt).
const AI_GENESIS_ATTACK_HP_SHARE: float = 0.75
const AI_GENESIS_DELIVER_MIN: int = 10
## Ein Waldstueck, dessen Faellauftrag sofort leerlief, ist fuer den Genesisgolem so viele KI-Takte gesperrt.
const AI_GENESIS_GROVE_BAN_TICKS: int = 60

# =============================================================================
# BUFFS (generisches Effektsystem)
# =============================================================================

## Feuerresistenz: der Brand macht hoechstens so viel Schaden je Sekunde
## (statt der ueblichen 15) und loest KEINE Panik aus. Gleicher Wert wie beim
## Golem, der dieselbe Kappe fest verdrahtet hat (GOLEM_BURN_DPS).
const BUFF_FIRE_RESIST_DPS_CAP: float = 5.0
## Bekehrungsresistenz: so lange muss ein Prediger auf das Ziel einreden, BEVOR
## es sich ueberhaupt hinsetzt. Danach laeuft die Bekehrung normal.
const BUFF_CONVERT_RESIST_DELAY: float = 3.0
## Der Vorlauf verfaellt, wenn so lange kein Bekehrungsversuch mehr kam — der
## Prediger hat aufgehoert. Muss ueber dem Scan-Takt (0,25 s) liegen.
const BUFF_CONVERT_RESIST_GRACE: float = 0.6
## Staerke: Angriffsmultiplikator je Stapel, multiplikativ (2 Stapel = 3,24x).
## Wirkt auf Nahkampf UND die Feuerbaelle des Feuerkriegers. Einzige Quelle bisher: die
## Techniker nach dem ersten auf dem Luftschiff (1,8 je Stapel, Nutzervorgabe 2026-11-21;
## vorher 1,5).
const BUFF_STRENGTH_MULT: float = 1.8
## Auren (z. B. die Fahrzeugboni des Technikers) werden jeden Tick mit dieser
## Restdauer aufgefrischt: faellt die Quelle weg, erlischt der Buff von selbst.
const BUFF_AURA_REFRESH: float = 0.5

# =============================================================================
# TECHNIKER
# =============================================================================

## Werte wie ein Brave — eigene Konstanten, damit sie getrennt justierbar sind.
const TECHNICIAN_HP: int = 70   # 60 -> 65 (2026-11-17) -> 70 (Nutzervorgabe 2026-12-07; vorher = BRAVE_HP)
const TECHNICIAN_SPEED: float = BRAVE_SPEED
## Nahkampf: halb Tritt, halb Faustschlag, kein Schubser.
const TECHNICIAN_SHOVE_CHANCE: float = 0.0
const TECHNICIAN_KICK_CHANCE: float = 0.5
## Fahrzeugboni ab dem ersten Techniker in der Besatzung.
## Tempo: einmalig, stapelt NICHT — ausser bei der Feuerramme: dort bringt jeder weitere
## Techniker TECHNICIAN_FIRERAM_SPEED_PER_EXTRA dazu (Nutzervorgabe 2026-11-21; 4er-Crew +48 %).
const TECHNICIAN_VEHICLE_SPEED_BONUS: float = 0.33
const TECHNICIAN_FIRERAM_SPEED_PER_EXTRA: float = 0.05
## Feuerrate: additive Aufschlaege. Der erste Techniker gibt nirgends Feuerrate,
## er zahlt in Resistenzen fuer die Techniker an Bord (Feuerramme seit 2026-09-09,
## Bolzenwerfer 2026-12-11, Katapult seit 2026-12-12 als Nutzervorgabe; dort bis
## dahin +20 %, bis 2026-11-21 +33 %). Jeder weitere: Katapult 15 % (6er-Crew seit
## 2026-12-12 +75 %, vorher +95 %), Feuerramme 12 % (vorher 10 %).
const TECHNICIAN_SIEGE_FIRERATE_BASE: float = 0.0
const TECHNICIAN_SIEGE_FIRERATE_PER_EXTRA: float = 0.15
const TECHNICIAN_FIRERAM_FIRERATE_BASE: float = 0.0
const TECHNICIAN_FIRERAM_FIRERATE_PER_EXTRA: float = 0.12
## Reichweite: der ERSTE Techniker laesst das Katapult 1 m weiter schiessen (Nutzervorgabe
## 2026-11-21; weitere bringen keine).
const TECHNICIAN_SIEGE_RANGE_BONUS: float = 1.0
## Zeppelin: Huellenreparatur wie die Feuerramme, Sekunden je Trefferpunkt.
const AIRSHIP_HULL_REGEN_TIME: float = 30.0

# =============================================================================
# RITUALKAMMER (experimentell, Nutzervorgabe 2026-11-16)
# =============================================================================
# Wie ein Ausbildungsgebaeude, aber heraus kommt niemand: der Brave ist weg. Je
# RITUAL_CHAMBER_BRAVES_PER_REWARD Opfer (je Stamm gezaehlt) bekommt ein zufaelliger
# eigener Golem einen Kill - ohne lebenden Golem gehen RITUAL_CHAMBER_MANA_REWARD
# Mana in einen der beiden Golemzauber. Nur mit dem Optionsschalter baubar.

const RITUAL_CHAMBER_FOOTPRINT: Vector2i = Vector2i(3, 3)
const RITUAL_CHAMBER_WOOD_COST: int = 25   # 20 until 2026-12-21 (user spec)
const RITUAL_CHAMBER_HP_FACTOR: float = HP_FRAGILE
const RITUAL_CHAMBER_HP: int = int(RITUAL_CHAMBER_WOOD_COST * BUILDING_HP_PER_WOOD * RITUAL_CHAMBER_HP_FACTOR)   # 450 until 2026-12-21
const RITUAL_CHAMBER_TRAINING_TIME: float = 1.5   # 1 until 2026-12-29 (user spec)
## Manakosten der Kammer als Vielfaches der Rate jedes Ausbildungsgebaeudes
## (TRAINING_MANA_PER_BUILDING), solange ein Brave drin ist — an die Zeit gekoppelt
## (Nutzervorgabe 2026-12-11): 2 x 0,6/s x 1,5 s = 1,8 Mana je Opfer (1,2 bei 1 s); eine
## schnellere Kammer macht das Opfer billiger.
const RITUAL_CHAMBER_MANA_MULT: float = 2.0
const RITUAL_CHAMBER_BRAVES_PER_REWARD: int = 2
## 10 -> 20 (Nutzervorgabe 2026-11-18); seitdem nur in einen AKTIVEN, nicht vollen Golemzauber (Golem, Daemonen-
## und Genesisgolem), und nur wenn keiner aktiv und offen ist, wie vorher in einen zufaelligen nicht vollen.
const RITUAL_CHAMBER_MANA_REWARD: float = 20.0
## Seit 2026-12-06 (Nutzervorgabe) geht das Mana in JEDEN Zauber mit hoechstens so vielen
## Ladungen (Erdbeben, Vulkan, Feuerregen, Supertornado, die drei Golemin-Zauber), zufaellig
## unter den eingeschalteten und nicht vollen; ist keiner eingeschaltet, in einen nicht vollen.
## Ein Stammesschalter (Tribe.ritual_feeds_golems) waehlt zwischen Golemin-Kills und Mana.
const RITUAL_CHAMBER_MANA_MAX_CHARGES: int = 2

# =============================================================================
# AUSBILDUNGSHALLE
# =============================================================================

const TRAINING_HALL_FOOTPRINT: Vector2i = Vector2i(4, 4)
const TRAINING_HALL_WOOD_COST: int = 10
const TRAINING_HALL_HP_FACTOR: float = HP_FRAGILE
const TRAINING_HALL_HP: int = int(TRAINING_HALL_WOOD_COST * BUILDING_HP_PER_WOOD * TRAINING_HALL_HP_FACTOR)   # 450 until 2026-12-21
const TRAINING_HALL_TRAINING_TIME: float = 7.0   # war 10,0, dann 8,0 (Nutzervorgaben 2026-11-21: -2 s, 2026-12-10: -1 s)

# =============================================================================
# ÜBERLEBEN (Spielmodus: 20 Wellen gegen eine kleine Basis, SurvivalMode)
# =============================================================================
# Testgelaende fuer Zauber und Golem: der Wellenstamm hat weder Gebaeude noch
# Schamanin noch KI. Alle Wellenwerte sind GANZZAHLIG gerechnet (Prozente statt
# Kommazahlen), damit Groesse und Mischung exakt aus der Wellennummer folgen.

## Anzahl der Wellen; danach gewinnt, wer den letzten Wellengegner toetet.
const SURVIVAL_WAVE_COUNT: int = 20
## Vorbereitungszeit bis zur ersten Welle.
const SURVIVAL_FIRST_WAVE_DELAY: float = 30.0
## Pause zwischen zwei Wellen, gemessen ab dem ERSCHEINEN der vorigen — nicht ab
## ihrem Tod. Das ergibt den steten Strom: wer langsam aufraeumt, hat zwei
## Wellen gleichzeitig am Hals.
const SURVIVAL_WAVE_INTERVAL: float = 45.0
## Wellengroesse: BASE + GROWTH * k + (GROWTH_SQ_PERCENT * k * k) / 100 mit
## k = Welle - 1. Ergibt 8 (Welle 1), 37 (Welle 10), 96 (Welle 20); alle 20
## Wellen zusammen 877 Einheiten — unter TRIBE_MAX_UNITS, der Hardcap kann eine
## Welle also selbst dann nicht kuerzen, wenn der Spieler keinen Gegner toetet.
const SURVIVAL_WAVE_BASE_SIZE: int = 8
const SURVIVAL_WAVE_GROWTH: int = 2
const SURVIVAL_WAVE_GROWTH_SQ_PERCENT: int = 14
## Mischung je Welle (abgerundet), der Rest sind Krieger: Krieger stellen die
## Mehrheit, Prediger bleiben wenige (Welle 1 hat noch keinen).
const SURVIVAL_FIREWARRIOR_PERCENT: int = 30
const SURVIVAL_PREACHER_PERCENT: int = 10
## Moegliche Spawnpunkte, gleichmaessig als Himmelsrichtungen um die Basis
## verteilt, jeweils am aeussersten begehbaren Punkt (Ufer bzw. Scheibenrand).
const SURVIVAL_SPAWN_POINTS: int = 8
## Aus so vielen Richtungen kommt eine Welle gleichzeitig: frueh aus zwei
## (gegenueber), ab SURVIVAL_LATE_FRONT_WAVE aus drei.
const SURVIVAL_FRONTS_EARLY: int = 2
const SURVIVAL_FRONTS_LATE: int = 3
const SURVIVAL_LATE_FRONT_WAVE: int = 8
## Um so viele Spawnpunkte dreht jede Welle weiter. Teilerfremd zu
## SURVIVAL_SPAWN_POINTS, damit nacheinander alle Richtungen drankommen.
const SURVIVAL_FRONT_ROTATION: int = 3
## Der Spawnpunkt liegt so viele Zellen innerhalb des aeussersten begehbaren
## Punkts (Platz fuer die Gruppe), aber nie naeher als MIN_DISTANCE an der Basis.
const SURVIVAL_SPAWN_INSET: int = 4
const SURVIVAL_SPAWN_MIN_DISTANCE: int = 30
## So oft bekommen untaetig herumstehende Wellengegner ein neues Angriffsziel
## (naechste Spielereinheit, sonst naechstes angreifbares Spielergebaeude).
const SURVIVAL_REGROUP_INTERVAL: float = 6.0
## Startbasis des Spielers: voll bemannte Huetten und freie Braves.
const SURVIVAL_START_HUTS: int = 3
const SURVIVAL_START_BRAVES: int = 12
## Zaubertestgelaende: mit JEDER neuen Welle sind alle Zauber des Spielers wieder
## voll geladen. Das normale Einkommen der kleinen Basis (~2 Mana/s) braechte
## sonst nach den Startladungen kaum einen Zauber nach (ein Golem kostet 800).
const SURVIVAL_REFILL_SPELLS_EACH_WAVE: bool = true
## UEBERLEBEN AUF GROSSER KARTE (Nutzervorgabe 2026-11-19): dieselbe Basis und dieselben 20 Wellen auf einer
## Insel doppelter Kantenlaenge (MapGenerator.ISLAND_LARGE, 288), der Zuwachs je Welle mal
## SURVIVAL_LARGE_GROWTH_MULT (lineare und quadratische Steigerung; die erste Welle bleibt 8), die Pause
## zwischen den Wellen mal SURVIVAL_LARGE_INTERVAL_MULT (90 s). Welle 10: 66, Welle 20: 184.
const SURVIVAL_LARGE_GROWTH_MULT: int = 2
const SURVIVAL_LARGE_INTERVAL_MULT: float = 2.0
## GOLEMSZENARIO (Nutzervorgabe 2026-11-19): der Spieler hat nur GOLEM_SURVIVAL_GOLEMS normale Golems,
## schon auf GOLEM_SURVIVAL_HEIGHT gewachsen (erste Sitzgroesse, 31,3 m); verloren erst, wenn alle tot sind.
## Endlose Wellen von allen Seiten in kleinen Trupps (jeder Spawnpunkt jede Welle): erste Welle
## GOLEM_SURVIVAL_FIRST_WAVE Einheiten, jede weitere GOLEM_SURVIVAL_WAVE_STEP mehr, alle
## GOLEM_SURVIVAL_INTERVAL Sekunden; die erste nach GOLEM_SURVIVAL_FIRST_DELAY.
const GOLEM_SURVIVAL_GOLEMS: int = 2
const GOLEM_SURVIVAL_HEIGHT: float = 31.3
const GOLEM_SURVIVAL_FIRST_WAVE: int = 50
const GOLEM_SURVIVAL_WAVE_STEP: int = 14
const GOLEM_SURVIVAL_INTERVAL: float = 45.0
const GOLEM_SURVIVAL_FIRST_DELAY: float = 20.0
## Abstand der beiden Golems von der Kartenmitte (Zellen, links und rechts).
const GOLEM_SURVIVAL_SPREAD: int = 10


# --- Vulkanwelt: Totem und Vulkane (Nutzervorgabe 2026-12-10) --------------------------
# Karte "Vulkanwelt" (MapGenerator.VOLCANO_WORLD), Regeln in TotemWorld. Jeder Stamm hat
# ein unzerstoerbares Totem; ein hineingeschickter Gefolgsmann verschwindet und
# beruhigt die Welt fuer TOTEM_CALM_TIME. Laeuft die Zeit ohne Opfer ab, brechen um
# die eigene Siedlung Vulkane aus: alle TOTEM_UNREST_INTERVAL einer, auf einem Ring,
# der in TOTEM_UNREST_APPROACH_TIME von START_DISTANCE auf MIN_DISTANCE schrumpft.
const TOTEM_FOOTPRINT: Vector2i = Vector2i(3, 3)
## Käfig mit Gefangenen (PrisonCage, Nutzervorgabe 2026-12-22): Grundfläche, Leben (nur für
## die Anzeige, er nimmt keinen Schaden) und Insassen ohne eigene Angabe.
const PRISON_CAGE_FOOTPRINT: Vector2i = Vector2i(3, 3)
const PRISON_CAGE_HP: int = 200
const PRISON_CAGE_PRISONERS: int = 6
## Nur fuer Anzeigen: das Totem nimmt keinen Schaden.
const TOTEM_HP: int = 1000
## "Ausbildungszeit" des Totems (Nutzervorgabe 2026-12-12: 3 min 50 s, vorher 2 s): so
## lange bleibt ein Gefolgsmann im Totem, dann ist er fort. Das Opfer ZAEHLT schon, wenn
## er hineingeht (Totem._admit_front); waehrenddessen stellen sich die naechsten an.
## Laeuft nicht schneller mit dem Gebaeudetempo der Schamanin (Totem.work_speed).
const TOTEM_SACRIFICE_TIME: float = 230.0
## Ruhe nach einem Opfer und zu Spielbeginn (s): "so etwa 4 min".
const TOTEM_CALM_TIME: float = 240.0
## Ab dieser Restzeit warnt die Anzeige, und die Augen des Totems gluehen staerker.
const TOTEM_WARNING_TIME: float = 60.0
## Erster Vulkan nach Ablauf der Zeit, danach alle TOTEM_UNREST_INTERVAL ("langsam").
const TOTEM_UNREST_FIRST_DELAY: float = 15.0
const TOTEM_UNREST_INTERVAL: float = 40.0
## Abstand des Ausbruchs von der Siedlungsmitte (m): beginnt bei START, erreicht nach
## TOTEM_UNREST_APPROACH_TIME Sekunden Unruhe MIN ("naeherkommend").
const TOTEM_UNREST_START_DISTANCE: float = 52.0
const TOTEM_UNREST_MIN_DISTANCE: float = 8.0
const TOTEM_UNREST_APPROACH_TIME: float = 300.0
## Kein Ausbruch naeher als das an einem Totem (Kegelradius 7 + Lavasaum): es muss
## erreichbar bleiben, sonst liesse sich die Unruhe nie beenden.
const TOTEM_SAFE_RADIUS: float = 13.0
## Die Mitte: erster Ausbruch nach FIRST_DELAY, danach alle MIN..MAX Sekunden,
## unabhaengig von den Totems. SMOOTH_DELAY nach einem Ausbruch (Kegel 3 s + Lava
## 20 s) wird die Ascheebene in SMOOTH_DURATION wieder eingeebnet.
const TOTEM_CENTER_FIRST_DELAY: float = 60.0
const TOTEM_CENTER_INTERVAL_MIN: float = 70.0
const TOTEM_CENTER_INTERVAL_MAX: float = 110.0
const TOTEM_CENTER_SMOOTH_DELAY: float = 30.0
const TOTEM_CENTER_SMOOTH_DURATION: float = 8.0
## Die KI schickt ihr Opfer, sobald die Restzeit hierunter faellt.
const TOTEM_AI_LEAD: float = 60.0
## Lage des Totems (Nutzervorgabe 2026-12-12, vorher neben der Basis): auf der Linie
## von der Kartenmitte zur Basis, sein Mittelpunkt so viele Meter ausserhalb des Randes
## der Ascheebene (MapGenerator.volcano_totem_site). Nicht in der Ebene, aber nah genug,
## dass die Lavabomben der Ausbrueche in der Mitte (bis VolcanoZone.BOMB_FAR = 19 m um
## den Kegel) die Wartenden treffen koennen.
const TOTEM_PLAIN_GAP: float = 4.0


# --- Nebel des Krieges (Nutzervorgabe 2026-12-20, FogOfWar) ----------------------------
## Jeder Stamm sieht nur, was seine Einheiten und Gebaeude sehen; gilt im Skirmish
## (MatchConfig.fog_of_war), nicht im Ueberleben und nicht in den Sandkaesten. Sichtweiten
## sind Radien in Metern ohne Sichtlinie (Huegel verdecken nichts).
## Fusseinheiten (Brave, Krieger, Feuerkrieger, Prediger, Techniker).
const FOG_SIGHT_UNIT: float = 10.0
## Schamanin.
const FOG_SIGHT_SHAMAN: float = 15.0
## Wachturm (fertig gebaut), ab seiner Mitte.
const FOG_SIGHT_WATCHTOWER: float = 15.0
## Jedes andere eigene Gebaeude, auch Baustellen: so weit ueber seinen Grundriss hinaus.
const FOG_SIGHT_BUILDING_MARGIN: float = 8.0
## Fahrzeuge sehen so weit wie ihre Reichweite (Katapult SIEGE_FIRE_RANGE, Bolzenwerfer
## FLAK_FIRE_RANGE), aber nie weniger als das (Feuerramme 5 m -> 10 m, Luftschiff).
## Unbemannte Fahrzeuge sehen nichts.
const FOG_SIGHT_VEHICLE_MIN: float = 10.0
## Goleminnen: ihre Reichweite (Golem.reach, waechst mit), mindestens das. Spaeter je nach
## Groesse (Vorschlag), vorerst nur die Reichweite.
const FOG_SIGHT_GOLEM_MIN: float = 10.0
## Kantenlaenge einer Sichtzelle in Metern (2 m: 144er-Karte = 72x72 Zellen je Stamm).
const FOG_CELL_SIZE: float = 2.0
## So oft wird die Sicht des Spielers neu berechnet (Sekunden); dazwischen blendet die
## Anzeige weich ueber. Hoechstens ein Stamm je Physikschritt, der am laengsten faellige.
const FOG_UPDATE_INTERVAL: float = 0.25
## Die KI-Staemme entscheiden einmal je Sekunde: ihre Sicht reicht halb so oft.
const FOG_UPDATE_INTERVAL_AI: float = 0.5


# --- Wetter (Nutzervorgabe 2026-12-22, Weather, plans/10q_weather.md) -------------------
## Neblig, Regen und Sturm gelten fuer alle Staemme gleich. Im Skirmish abschaltbar
## (MatchConfig.weather, Voreinstellung aus), in Missionen setzt sie das Skript.
## Neblig und Sturm: so viel weniger weit sieht alles, was sieht (Meter).
const WEATHER_SIGHT_LOSS: float = 3.0
## Regen und Sturm: Schaden von Feuerbaellen, Katapultsteinen und Bolzen (auch der
## Dampfpanzer). Zerstoerungsstufen an Gebaeuden bleiben bei jedem Wetter gleich.
const WEATHER_RANGED_FACTOR: float = 0.8
## Regen und Sturm: Branddauer von Einheiten und Tieren (Schaden je Sekunde bleibt).
const WEATHER_BURN_FACTOR: float = 0.5
## Regen: Wachstum und Vermehrung der Baeume.
const WEATHER_TREE_FACTOR: float = 1.5
## Ueberblendung zwischen zwei Wetterarten (Sekunden); die Wirkung wechselt in der Mitte.
const WEATHER_FADE_TIME: float = 20.0
## Abstand der Wetterentscheidungen in Sekunden. Im Skirmish kann es sonnig bleiben.
const WEATHER_CHANGE_MIN: float = 180.0
const WEATHER_CHANGE_MAX: float = 300.0
## Sturm: Sekunden zwischen zwei Blitzeinschlaegen an zufaelliger Stelle der Scheibe. Jeder wirkt
## wie der Zauber Blitz, trifft aber alle Staemme gleich (Nutzervorgabe 2026-12-23).
const WEATHER_STRIKE_MIN: float = 8.0
const WEATHER_STRIKE_MAX: float = 18.0


# --- Tiere (Nutzervorgabe 2026-12-21, AnimalManager) -----------------------------------
## Neutrale Tiere der Welt: Hirschkuh, Hirsch und Affe. Sie gehoeren keinem Stamm, niemand
## greift sie an, und man kann (noch) nichts mit ihnen tun. Sie fressen an Ort und Stelle,
## ziehen ab und zu ein Stueck weiter, halten sich bei Baeumen und fern von Gebaeuden auf
## und fliehen vor jeder Einheit, die naeher kommt als ihr Fluchtradius. Wie viele Rudel
## eine Welt hat, sagt WorldLook.animal_density.
## Rudelgroesse (Tiere je Rudel, von .. bis). Ein Hirschrudel hat genau einen Hirsch.
const ANIMAL_DEER_HERD_MIN: int = 2
const ANIMAL_DEER_HERD_MAX: int = 4
const ANIMAL_MONKEY_HERD_MIN: int = 3
const ANIMAL_MONKEY_HERD_MAX: int = 6   # 5 bis 2026-12-22 (Nutzervorgabe)
## Anteil der Affenhorden an allen Rudeln (sie brauchen dichteren Wald, siehe unten).
const ANIMAL_MONKEY_SHARE: float = 0.45
## Obergrenze (Nutzervorgabe 2026-12-22): ein Tier je ANIMAL_TREES_PER_ANIMAL Baeume der Welt
## (AnimalManager.animal_cap, liest nur die Laenge der Baumliste). Sie bremst Geburten, Ansiedeln
## und Zuwanderung; lebende Tiere bleiben, auch wenn der Wald schwindet. Vorher fest 80 Tiere
## und 4 je Rudel.
const ANIMAL_TREES_PER_ANIMAL: float = 2.0
## Mehr wilde Tiere traegt keine Welt (2026-12-22): so viele, wie 1000 Baeume ernaehren. Seit
## die grossen Karten bis 8000 Baeume haben, waeren es sonst Tausende (Rechenzeit).
const ANIMAL_CAP_MAX: int = 500
## Plagetiere (Zauber Stampede, Nutzervorgabe 2026-12-22): vierfache Obergrenze, siebenfache
## Vermehrungs- und Wachstumsrate (am selben Tag vorher 4/4 und 8/10, mit langsameren Grundraten), doppelte Lebenspunkte. Sie fliehen vor niemandem (ausser
## brennend), meiden keine Gebaeude und nehmen den naechsten Baum oder Holzstapel mit Holz, egal wem er dient (keine Bretter).
const PLAGUE_CAP_FACTOR: float = 4.0
const PLAGUE_BIRTH_FACTOR: float = 7.0
const PLAGUE_GROWTH_FACTOR: float = 7.0
const PLAGUE_HEALTH_FACTOR: int = 2
## Wer ein Plagetier angreift, wird gebissen: Nahkampf wie ein Brave, der nur mit der Faust
## schlaegt; bei Fahrzeugen die aeussere Mannschaft, beim Dampfpanzer der Rumpf. Es gibt auf, wenn der Gegner weiter weg ist als der Leinenradius (m, auch ab dem
## Ort des Angriffs) oder PLAGUE_FIGHT_TIME Sekunden lang kein Schlag faellt.
const PLAGUE_DAMAGE: int = MELEE_PUNCH
## Affen treffen mit jedem Schlag wie ein Tritt des Braves (Nutzervorgabe 2026-12-22).
const PLAGUE_DAMAGE_MONKEY: int = MELEE_KICK
const PLAGUE_FIGHT_COOLDOWN: float = ATTACK_COOLDOWN
const PLAGUE_FIGHT_LEASH: float = 20.0
const PLAGUE_FIGHT_TIME: float = 8.0
const PLAGUE_REPATH_INTERVAL: float = 1.0
## So viel Holz frisst ein Plagetier vor einem Jungen (Nutzervorgabe 2026-12-22; wilde Tiere 1).
## Hat der Baum oder Stapel nur noch eins, genuegt das auch.
const PLAGUE_WOOD_PER_BIRTH: int = 2
## Ein erlegtes Plagetier gibt nur mit dieser Chance Fleisch (Nutzervorgabe 2026-12-22).
const PLAGUE_MEAT_CHANCE: float = 0.1
## Paart sich ein wildes Tier mit einem erwachsenen Plagetier seiner Art in diesem Umkreis (m),
## ist das Junge eine Plage.
const PLAGUE_MATE_RADIUS: float = 12.0
## Suchringe (m) nach dem naechsten Baum oder Holzstapel, danach die ganze Karte; Trab zum Baum = Anteil des
## Fluchttempos. Erste Geburt nach der Beschwoerung in hoechstens PLAGUE_FIRST_BIRTH Sekunden.
const PLAGUE_FEED_RINGS: Array[float] = [8.0, 32.0]
const PLAGUE_TROT: float = 0.5
const PLAGUE_FIRST_BIRTH: float = 3.0
## Fluchtradius in Metern: kommt eine Einheit (jedes Stammes) naeher, fliehen sie.
const ANIMAL_FLEE_RADIUS_DEER: float = 11.0
const ANIMAL_FLEE_RADIUS_MONKEY: float = 8.0
## So weit fliehen sie mindestens (Meter), bevor sie neu schauen.
const ANIMAL_FLEE_DISTANCE: float = 16.0
## Tempo in m/s: beim Weiterziehen und auf der Flucht (eine Einheit geht 3 bis 4 m/s).
const ANIMAL_WALK_SPEED_DEER: float = 1.1
const ANIMAL_FLEE_SPEED_DEER: float = 6.5
const ANIMAL_WALK_SPEED_MONKEY: float = 0.9
const ANIMAL_FLEE_SPEED_MONKEY: float = 4.5
## Erschoepfung (Nutzervorgabe 2026-12-21): ein fliehendes Tier sprintet hoechstens
## ANIMAL_SPRINT_TIME Sekunden am Stueck mit ANIMAL_FLEE_SPEED_*, danach ist es
## ANIMAL_EXHAUST_TIME Sekunden erschoepft und flieht nur noch im Ruhelauf
## (ANIMAL_WALK_SPEED_*: Reh und Hirsch 1,1 m/s, Affe 0,9 m/s; ein Brave laeuft 4 m/s).
## Danach ist der Sprint wieder voll; beruhigt es sich vorher, ebenso.
const ANIMAL_SPRINT_TIME: float = 5.0
const ANIMAL_EXHAUST_TIME: float = 30.0
## Nach der Flucht so viele Sekunden ohne Einheit im Fluchtradius, dann fressen sie wieder.
const ANIMAL_CALM_TIME: float = 4.0
## Ein fliehendes Tier steckt die anderen seines Rudels in diesem Umkreis (Meter) an.
const ANIMAL_ALARM_RADIUS: float = 14.0
## Fressen an einer Stelle (Sekunden, von .. bis), dann ein Stueck weiter.
const ANIMAL_GRAZE_TIME_MIN: float = 6.0
const ANIMAL_GRAZE_TIME_MAX: float = 16.0
## Ein Weiterziehen fuehrt so weit (Meter, von .. bis) und bleibt in diesem Umkreis um
## den Ort, an dem das Rudel sich niedergelassen hat (nach einer Flucht: wo es zur Ruhe kam).
const ANIMAL_ROAM_STEP_MIN: float = 3.0
const ANIMAL_ROAM_STEP_MAX: float = 9.0
const ANIMAL_ROAM_RADIUS: float = 18.0
## Grazing herds keep together: a next spot farther than this from the mean of the
## others weighs less (0,6 per metre), so the herd drifts as one and regroups after a flight.
const ANIMAL_HERD_KEEP: float = 6.0
## Gebaeude meiden: kein Ziel naeher als das (Meter ab der Mitte des Gebaeudes); steht ein
## Gebaeude naeher, ziehen sie weg. Beim Ansiedeln halten Rudel den groesseren Abstand.
const ANIMAL_BUILDING_AVOID: float = 20.0
const ANIMAL_SPAWN_BUILDING_CLEAR: float = 32.0
## Beim Ansiedeln kein Rudel naeher an einer Einheit als das (Meter).
const ANIMAL_SPAWN_UNIT_CLEAR: float = 26.0
## Naehe zu Baeumen: gezaehlt wird im Umkreis (Meter); ein Rudel siedelt nur, wo mindestens
## so viele Baeume stehen (Affen brauchen mehr), und beim Weiterziehen zaehlt jeder Baum
## (bis zur Kappung) fuer das Ziel.
const ANIMAL_TREE_RADIUS: float = 8.0
const ANIMAL_SPAWN_TREES_DEER: int = 2
const ANIMAL_SPAWN_TREES_MONKEY: int = 4   # 5 bis 2026-12-22 (Nutzervorgabe)
const ANIMAL_TREE_SCORE_CAP: int = 6
## Lebenspunkte (Nutzervorgabe 2026-12-21, zum Vergleich: Brave 60, Krieger 120). Schaden
## geht nur ueber AnimalManager.hurt; nur Plagetiere wehren sich (PLAGUE_*). Flug, Purzeln, Brennen und
## Sterbe-Clip kommen mit plans/10p Stufe 1b.
const ANIMAL_HP_DEER: int = 30   # 50 bis 2026-12-21 (Nutzervorgabe)
const ANIMAL_HP_STAG: int = 30   # 80 bis 2026-12-21 (Nutzervorgabe)
const ANIMAL_HP_MONKEY: int = 20   # 35 bis 2026-12-21 (Nutzervorgabe)
## Vermehrung (Nutzervorgabe 2026-12-21, AnimalManager.start_feeding / split_herd / immigrate).
## Die Welt traegt ein Tier je zwei Baeume (ANIMAL_TREES_PER_ANIMAL). Darunter bekommt ein ruhiges Rudel mit zwei erwachsenen Tieren, Baeumen wie
## beim Ansiedeln und ohne Gebaeude in ANIMAL_BUILDING_AVOID alle 90 bis 150 s ein Junges
## (Hirschrudel: zur Haelfte Hirsch, zur Haelfte Hirschkuh).
## Jagd und Angriff auf Tiere (plans/10p Stufe 3, Nutzervorgabe 2026-12-21; Unit.State.HUNT):
## Rechtsklick auf ein Tier. Verfolgen geradeaus, solange der Weg frei ist, sonst ein neuer Weg
## hoechstens alle HUNT_REPATH_INTERVAL s. Nahkampf trifft bis HUNT_MELEE_REACH (MELEE_RANGE
## plus Tierkoerper). Ein Brave, dessen Tier ein anderer erlegt hat, nimmt das naechste
## desselben Rudels in HUNT_NEXT_RADIUS; die Beute gilt in HUNT_DELIVER_RADIUS um den
## Abgabepunkt des Reinkarnationsplatzes (ohne Platz: der naechsten eigenen Huette) als abgegeben.
const HUNT_REPATH_INTERVAL: float = 0.5
const HUNT_MELEE_REACH: float = 1.5
const HUNT_NEXT_RADIUS: float = 16.0
const HUNT_DELIVER_RADIUS: float = 2.0
## Nebel (plans/10p Stufe 5, 2026-12-21): ein Jaeger folgt der Faehrte seines Tiers bis zu dieser
## Entfernung auch ohne Sicht (ein Reh gewinnt im Sprint ueber 20 m, ein Brave sieht 10 m).
const HUNT_TRACK_RADIUS: float = 30.0
## „Tiere jagen“ im Gebiet (Taste L, Nutzervorgabe 2026-12-21, Brave.order_hunt_area): die Rudel,
## die beim Befehl im Gebiet standen, gelten auch noch so viele Meter um das Gebiet als Ziel (sie
## fliehen ja hinaus; mit 40 m entkam jedes dritte Tier, mit 70 m keins, gemessen 2026-12-21). Jeder weitere Jaeger am selben Tier zaehlt bei der Wahl wie so viele Meter
## Weg, so verteilen sich die Jaeger. Suchtakt ohne Ziel in s.
const HUNT_AREA_STRAY: float = 70.0
const HUNT_SHARE_PENALTY: float = 30.0
const HUNT_AREA_SEARCH: float = 0.5
## So viele Meter weiter als alles andere sieht ein Stamm Tiere (FogOfWar.sees_animal): Rehe
## fliehen bei 11 m, Einheiten sehen 10 m, sonst waeren sie nie anzuklicken.
const ANIMAL_SIGHT_BONUS: float = 8.0
## Jagdfleisch (plans/10p Stufe 4, Nutzervorgabe 2026-12-21): ein abgegebenes Tier = 1 Fleisch,
## wirkt sofort wie Zuchtfleisch (MEAT_BUFF_PEOPLE Huettenleute, MEAT_BUFF_TIME s), aber nur mit
## +25 % und unabhaengig von der Bevoelkerungsgroesse. Sind alle versorgt, setzt es den aeltesten
## Jagdbuff wieder auf MEAT_BUFF_TIME (Nutzervorgabe 2026-12-22, Tribe.deliver_hunt_meat).
const HUNT_MEAT_BONUS: float = 0.25
const ANIMAL_BIRTH_TIME_MIN: float = 90.0
const ANIMAL_BIRTH_TIME_MAX: float = 150.0   # 180 bis 2026-12-22 (Nutzervorgabe)
## Chance, dass zugleich eine zweite Mutter aufbricht, nach Rudelgroesse (lebende Tiere, Junge
## mitgezaehlt; Nutzervorgabe 2026-12-22): Index = Groesse, darueber gilt der letzte Wert. Ab
## 5 Tieren betrifft das nur Affen (Rehrudel haben hoechstens 4); am selben Tag vorher 30/50/80 %
## bei 4/5/6. Mit der dritten Mutter vermehren sich Affen bei viel Wald staerker als Rehe
## (gerechnet 39 gegen 34 % Zuwachs je Geburtstakt).
const ANIMAL_SECOND_MOTHER_CHANCE: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.2, 1.0]
## Ebenso fuer eine dritte Mutter, wenn die zweite aufbricht.
const ANIMAL_THIRD_MOTHER_CHANCE: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.5, 1.0]
## Jungtiere wachsen in dieser Zeit (s) von ANIMAL_YOUNG_SCALE auf volle Groesse; erst dann
## pflanzen sie sich fort, und ein junger Hirsch traegt erst dann Geweih.
const ANIMAL_GROW_TIME: float = 150.0   # 300 bis 2026-12-22 (Nutzervorgabe)
const ANIMAL_YOUNG_SCALE: float = 0.6
## Ein Rudel ueber seiner Hoechstgroesse teilt sich: die Haelfte der Erwachsenen zieht 30 bis
## 60 m weiter (Baeume, kein Gebaeude, kein anderes Rudel in 24 m) und bildet ein neues Rudel.
## Findet sich kein Platz, versucht es das bei jedem Geburtstakt wieder (Nutzervorgabe 2026-12-22).
const ANIMAL_SPLIT_DISTANCE_MIN: float = 30.0
const ANIMAL_SPLIT_DISTANCE_MAX: float = 60.0
## Zuwanderung: lebt weniger als die Haelfte der tragbaren Tiere (bejagt), wandert alle 240 s
## ein kleines Rudel ein, wo der Spieler es nicht sieht. Nur mit MatchConfig.animal_immigration
## (Nutzervorgabe 2026-12-21: Standard aus, im Skirmish nie, fuer spaetere Missionen).
const ANIMAL_IMMIGRATION_TIME: float = 240.0
const ANIMAL_IMMIGRATION_BELOW: float = 0.5
## Skirmish (Nutzervorgabe 2026-12-21, im Spiel seit plans/10p Stufe 5): Rudeldichte der Karten
## ausser der Vulkanwelt, abschaltbar im Skirmish-Menue (MatchConfig.animals, Direktstart
## `-- no_animals`).
const ANIMAL_DENSITY_SKIRMISH: float = 0.00015
## Vor jedem Jungen frisst die Mutter ein Holz von einem Baum neben dem Rudel (Nutzervorgabe
## 2026-12-21, AnimalManager.start_feeding): ein Baum mit Holz in ANIMAL_FEED_RADIUS, den kein
## Holzfaeller beansprucht; sie geht auf ein freies Feld daneben und frisst ANIMAL_FEED_TIME
## Sekunden. Dann verliert der Baum ein Holz (eine Wuchsstufe, das letzte Holz faellt ihn) und
## das Junge kommt. Flucht, ein verschwundener oder brennender Baum brechen ab (kein Junges).
const ANIMAL_FEED_RADIUS: float = 8.0
const ANIMAL_FEED_TIME: float = 8.0
## So nah (m, flach) muss sie am Baum stehen; der Dornbusch rechnet seine gesperrten Felder dazu.
const ANIMAL_FEED_REACH: float = 1.6

# --- Kampagne: Bausteine der Missionen (I.6, 2026-12-24) ---------------------------------

## Feindliche Schamanin per Skript (MissionShaman): je Zauber der Abstand zwischen zwei
## Zaubern und die Zeit bis zum ersten (s). Der teuerste zuerst: sind zwei faellig, kommt er dran.
const MISSION_SHAMAN_RHYTHM: Dictionary = {
	&"lightning": [45.0, 20.0], &"swarm": [30.0, 10.0], &"fireball": [12.0, 3.0]}
const MISSION_SHAMAN_CAST_GAP: float = 2.0    # Pause nach jedem Zauber
const MISSION_SHAMAN_RETRY: float = 2.0       # nach einem unterbrochenen Zauber
const MISSION_SHAMAN_SIGHT: float = 28.0
## So weit (m) geht sie fuer einen Zauber ueber dessen Reichweite hinaus vor.
const MISSION_SHAMAN_STEP_UP: float = 5.0
## Abstand zum naechsten Gegner (m): darunter weicht sie zurueck, bis BACK; ueber MAX geht sie
## ihren Leuten nach.
const MISSION_SHAMAN_KEEP_MIN: float = 7.0
const MISSION_SHAMAN_KEEP_BACK: float = 12.0
const MISSION_SHAMAN_KEEP_MAX: float = 16.0
## Weiter (m) laesst sie sich nicht von ihrem Platz abdraengen, und nur so oft (s) weicht sie
## aus: wer ihr nachsetzt, bekommt sie zu fassen, und sie wehrt sich.
const MISSION_SHAMAN_LEASH: float = 15.0
const MISSION_SHAMAN_BACK_EVERY: float = 6.0
## Besiegt kniet sie so lange (s), dann fliegt sie so hoch (m) ueber dem Boden nach Hause.
const MISSION_SHAMAN_KNEEL_TIME: float = 1.5
const MISSION_SHAMAN_FLIGHT_LIFT: float = 7.0
## Der Spieler sieht so lange (s) den Umkreis (m), in dem sie faellt, sonst verschluckt der
## Nebel ihren Abflug.
const MISSION_SHAMAN_SEEN_RADIUS: float = 20.0
const MISSION_SHAMAN_SEEN_TIME: float = 8.0
## Reh als Fuehrer (MissionGuide): Tempo (m/s; die Woelfin laeuft 4,8), so weit laeuft es
## voraus, und erst so nah (m) laeuft es weiter.
const MISSION_GUIDE_SPEED: float = 6.0
const MISSION_GUIDE_LEAD: float = 16.0
const MISSION_GUIDE_NEAR: float = 8.0
