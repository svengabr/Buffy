# Buffy – Readycheck-Übersicht (kurzes Design)

Stand: 2026-12-15 · Wunsch von Sven: Als Raidleiter oder Assistent beim Readycheck sehen, wer welche Buffs hat und was fehlt.
Mocks: `docs/mockups/readycheck.html`.

## Entschieden (Sven)

- **Variante A, die Tabelle:** eine Zeile pro Spieler, eine Spalte pro Buff. (Verworfen: B, eine Liste nur der Lücken;
  C, ein Gitter wie Raidframes.)
- **Läuft allein:** Niemand sonst im Raid braucht BuffY. Kein Datenaustausch zwischen Addons.
- **Taschen der anderen** sind nicht relevant.

## Was der Client über andere verrät

- Buffs mit Restzeit: ja, außerhalb des Kampfes (im Kampf und im Encounter sind Auren geheim).
- Spec: ja, über Betrachten (`NotifyInspect`, Talente aus der Trait-Config -1 wie in Guildy). Einer nach dem anderen,
  sobald der Raid steht; das Ergebnis bleibt bis zum Neuladen gemerkt.
- Waffenöle, Wetzsteine und Gifte: nein (`GetWeaponEnchantInfo` kennt nur die eigene Waffe). Keine Spalte dafür.

## Was als Lücke zählt (Claude, änderbar im Fenster unter „Pflicht“)

- Fläschchen, Essen und mindestens 3 Elixiere; jedes davon lässt sich abschalten oder ändern.
- Alle Klassenbuffs stehen immer in der Tabelle, auch wenn die Klasse fehlt, die sie gibt (Sven, 2026-12-15): Man hat sie
  oft von außerhalb der Gruppe. Als Lücke zählen sie nur, wenn die Klasse im Raid ist: Seelenstärke, Intelligenz (nur Manaklassen), Mal der Wildnis, Segen.
- Willenskraft erst, wenn sie mindestens einer im Raid hat: Ob ein Priester sie geskillt hat, sieht man sonst nicht.
- Segen: Könige plus Weisheit für Zauberer und Heiler (Sven, 2026-12-15), Könige plus Macht für Nahkämpfer, Jäger und
  Tanks, alle drei für Wilder Kampf (Katze und Bär, Sven). Jeder gewünschte Segen hat seinen festen Platz; verlangt werden so viele, wie Paladine im Raid sind. Andere Segen sieht man, sie
  zählen aber nicht. Forever hat nur diese drei.
- Elixiere zählen nur in den Zeilen der Spec (`Data/Specs.lua`). Ist die Spec noch unbekannt, zählt jedes Elixier.

## Bedienung (Claude)

- Öffnet sich beim Readycheck im Raid, wenn du Leiter oder Assistent bist (abschaltbar), sonst `/buffy raid` oder Shift-Klick auf
  den Minimap-Button. Beim Pull geht das Fenster zu.
- Klick auf einen Buff im Kopf sagt an, wem er fehlt und wer ihn geben kann. Klick auf einen Spieler flüstert ihm, was fehlt.
- „Lücken ansagen“ schreibt alles in den Raid-Chat. Sperrt das Spiel den Chat gerade, steht der Text nur bei dir.
- `/buffy raid test` und `/buffy raid test 40` zeigen das Fenster mit erfundenen Spielern.

## Aufbau (Claude)

- `Data/RaidBuffs.lua`: die Klassenbuffs. `Core/Raid.lua`, rein: aus Mitgliedern und Pflicht werden Zeilen, Lücken und
  Chatzeilen. `Core/RaidDemo.lua`, rein: der erfundene Raid.
- `Game/Raid.lua`: Mitglieder, Antworten und Auren lesen, Betrachten in einer Warteschlange. Liest nur, solange das Fenster
  offen ist (Betrachten: solange die Gruppe steht und nicht gekämpft wird).
- `UI/Raid.lua`: das Fenster. Keine Secure-Frames, deshalb darf es jederzeit auf- und zugehen.
