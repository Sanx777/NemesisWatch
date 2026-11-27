# NemesisWatch (WoW: Forever AddOn)

Ein leichtgewichtiges Open-World-PvP-AddOn für **World of Warcraft: Forever** (`Interface: 16001`), das dich vor Spielern der gegnerischen Fraktion und deinen persönlichen **Nemesis-Gegnern** warnt — inklusive skalierbarer Pixel-Art-Figur.

## Features

- **Fraktionsabhängige, animierte Pixel-Figur** (standardmäßig `64×64 px` in Skill-Slot-Größe, stufenlos skalierbar von `36 px` bis `256 px` mit scharfem `NEAREST`-Pixelfilter):
  - **Allianz:** Eigens gepixelter menschlicher **Fußsoldat (Footman-Stil)** mit Flügelhelm, Turmschild & Schwert.
  - **Horde:** Eigens gepixelter **Ork-Grunzer (Grunt-Stil)** mit Hörnerhelm, Hauern & schwerer Streitaxt.
  - **Ruhig (`IDLE`):** Hält entspannt Wache.
  - **Gegnerische Fraktion in Sicht (`ENEMY`):** Wedelt warnend mit Schwert bzw. Streitaxt + Zähler für gespottete Feinde.
  - **Nemesis entdeckt (`NEMESIS`):** Wechselt zum passenden wütenden Footman- bzw. Ork-Kopf mit pulsierendem Rahmen.
- **Visuelles Warn-Banner & Chat-Warnung**, sobald ein gespeicherter Nemesis in erlaubter Reichweite (~40 Yards Nameplate-Sichtweite / Target / Mouseover) auftaucht.
- **Optionaler, dezenter Hinweiston** bei Sichtung der gegnerischen Fraktion (3 wählbare In-Game-Töne mit Vorschau).
- **Automatische & manuelle Nemesis-Erfassung** mit Sieg/Niederlage-Bilanz und letzter bekannter Zone.
- **Schlachtfeld- & Instanz-Schutz:** Pausiert und blendet sich in BGs (*Warsongschlucht*, *Arathibecken*, *Alteractal*, *The Darkspear Islands*) sowie Dungeons/Raids automatisch komplett aus. Volle Kompatibilität mit Blizzards *Secret Values*-System.

## Installation

### Option A: Automatisch über WowUp (empfohlen — inkl. Auto-Updates)
1. Öffne **WowUp** (ab Version 2.24) und wähle oben rechts als Spielclient **World of Warcraft: Forever** aus.
2. Wechsle zum Reiter **AddOns holen** (*Get Addons*) → klicke oben rechts auf **Von URL installieren** (*Install from URL*).
3. Füge folgende URL ein und klicke auf **Importieren / Installieren**:
   ```text
   https://github.com/Sanx777/NemesisWatch
   ```

### Option B: Manuell per fertiger Release-ZIP (ohne Umbenennen)
1. Lade unter [**Releases**](https://github.com/Sanx777/NemesisWatch/releases/latest) die aktuelle **`NemesisWatch-v1.1.0.zip`** herunter.
2. Entpacke den darin enthaltenen Ordner `NemesisWatch` direkt nach:
   ```text
   World of Warcraft\_forever_\Interface\AddOns\
   ```
   *(Der Pfad zur `.toc`-Datei lautet danach `...\Interface\AddOns\NemesisWatch\NemesisWatch_Forever.toc`.)*

*(Tipp: Schalte im Spiel die feindlichen Namensplaketten mit `V` ein, damit Gegner im ~40-Yard-Umkreis automatisch erkannt werden.)*

## Befehle im Spiel

- **Rechtsklick auf die Pixel-Figur** oder `/nw` — Öffnet das Einstellungs-, Listen- und Test-Menü
- `/nw add [Name] [Notiz]` — Aktuelles Ziel oder benannten Spieler als Nemesis speichern
- `/nw remove <Name>` — Nemesis von der Liste entfernen
- `/nw list` — Gespeicherte Nemesis-Bilanz im Chat ausgeben
- `/nw scale <0.6 - 4.0>` — Größe der Pixel-Figur ändern (alternativ Ecke ziehen oder `Shift + Mausrad`)
- `/nw sound` — Fraktions-Hinweiston an/aus
- `/nw lock` — Position & Größe sperren/entsperren
- `/nw test [idle|enemy|nemesis]` — Vorschau der Animationen, Töne & Warnungen
