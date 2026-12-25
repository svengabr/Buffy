# BuffY am Charakterfenster (Variante A „Tafel“)

Stand 2026-12-21. Entworfen als HTML-Mock (Variante A „Tafel“ von dreien, nicht im Repository). Ersetzt das frei schwebende Board und
seine drei Layouts (`2026-12-14-buffy-layouts.md`).

## Entscheidungen (Sven, 2026-12-21)

- Das Board lebt nur noch rechts neben dem Charakterfenster (Taste C), rechts von dessen Seitenreitern. Es
  öffnet und schließt mit dem Fenster, auf allen Reitern.
- Das freie Board, die Layouts Spalte und Leiste, Verschieben, Größe, Hintergrund, Rahmen und der Layout-Tab der
  Optionen fallen weg.
- BuffY öffnet und schließt das Charakterfenster nie selbst (Nachtrag 2026-12-21, Fehler im Spiel): aus Addon-Code
  laufen dessen Skripte „tainted“ und scheitern an Forevers Secret Values (Lebenstext des Spielerrahmens). Ready
  Check, Raid-Betreten und `/buffy` zeigen das Panel allein an seinem Platz; mit C dockt es an. Die
  Tastenbelegung ist ein sicherer Klick auf `CharacterMicroButton` (`CLICK BuffyCharacterButton:LeftButton`).
- Der Minimap-Button entfällt (Sven, 2026-12-21).
- Das Panel ist einklappbar (Pfeil im Kopf → schmaler Griff am Fensterrand), gespeichert pro Charakter.
- Kein Scrollbalken: Reihenhöhe und Icongröße richten sich nach der Höhe des Charakterfensters und der Zahl der
  Reihen (36 px bis 20 px). Reicht auch das nicht, wird das Panel höher als das Fenster, nie abgeschnitten.
- Editiermodus: Icons einer Reihe per Ziehen nach links/rechts umsortieren (links = erste Wahl), Items
  ausblenden (×), eigene Consumables hinzufügen (+: Suche nach Name, Item aus der Tasche auf + ziehen, oder
  Shift-Klick auf ein Item, solange das Suchfeld den Fokus hat). Gilt pro Spec für alle Charaktere
  (`BuffyDB.custom[spec][row]`).
- Datenfix: Elemental Sharpening Stone (18262) fehlte in `Data/Items.lua`, obwohl Design und Guides ihn nennen.

## Aufbau des Panels

Kopf: Spec (Gold) und Herkunft, rechts „x/n aktiv“, Bearbeiten, Optionen, Einklappen. Darunter ein Streifen mit
einem Strich je Reihe in Statusfarbe. Dann Abschnitte mit Haarlinie: Fläschchen & Elixiere, Essen & Trinken,
Waffe, Situativ (Ödland, Schriftrollen), Vorrat. Jede Reihe: Statuszeichen · Reihenname · Icons in
Prioritätsreihenfolge (alle gleich groß) · rechts Restzeit (unter 10 min orange), „Tasche“ (gelb), „fehlt“
(rot), bei Vorrat die Abklingzeit oder „bereit“. Fuß: Klick benutzen, Shift-Klick Auktionshaus.

Farben nur für Status: grün aktiv, gelb in der Tasche, rot fehlt, orange läuft bald ab. Eigene Items haben eine
blaue Ecke.

## Technik

- `Core/Custom.lua` (rein): Anpassungen einer Spec lesen und ändern (verschieben, ausblenden, hinzufügen,
  zurücksetzen), auf Zellen anwenden.
- `Core/Board.lua`: `opts.custom` wendet die Anpassungen an; unbekannte Items bekommen ein Ersatz-Item mit der
  ersten Gruppe der Reihe, aktiv erkannt über den Benutzen-Zauber des Clients (`state.itemSpell`).
- `Core/Layout.lua` (rein): Abschnitte und Reihen auf eine Höhe verteilen.
- `UI/Board.lua`: das Panel. Es hängt an `UIParent` (sichere Buttons) und ist an `CharacterFrame` verankert;
  im Kampf ist es verborgen (sichere Buttons ändern sich nur außerhalb), nach dem Kampf kommt es zurück, wenn
  das Charakterfenster offen ist. Ein Panel, das sich selbst geöffnet hat, bleibt nach dem Pull zu (Option).
  Öffnet der Spieler es im Kampf (Charakterfenster, Minimap-Button, `/buffy`), erscheint ein Board nur zum Ansehen
  ohne sichere Buttons (`UI.combat`, 2026-12-25); danach übernimmt wieder das normale.
