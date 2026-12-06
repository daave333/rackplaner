# Rackplaner

Native Mac-App zur Rackplanung für die Veranstaltungstechnik. Läuft komplett lokal, ohne Server.

## Technik

- **Swift / SwiftUI**, macOS 14 (Sonoma) oder neuer
- **RackplanerKit**: Swift-Paket mit Datenmodell, Gerätebibliothek und Dateiformat, unabhängig von der Oberfläche und mit Tests
- **XcodeGen** erzeugt das Xcode-Projekt aus `project.yml` (das `.xcodeproj` liegt nicht im Repo)

## Starten

Voraussetzung: Xcode 16 oder neuer und [Homebrew](https://brew.sh).

```sh
brew install xcodegen
xcodegen generate
open Rackplaner.xcodeproj
```

In Xcode das Schema **Rackplaner** wählen und mit ⌘R starten.

Nur die Tests des Kerns (ohne Xcode-Projekt):

```sh
swift test --package-path RackplanerKit
```

## Aufbau

```
App/Rackplaner/        SwiftUI-Oberfläche (Fenster, Rackansicht, Bibliothek)
RackplanerKit/         Datenmodell, Bibliothek, Dateiformat + Tests
  Sources/RackplanerKit/Resources/Library/   mitgelieferte Gerätebibliothek, eine JSON-Datei pro Hersteller
schemas/               JSON-Schemas für Bibliothek und Projektdateien
project.yml            Definition des Xcode-Projekts (XcodeGen)
```

## Dateiformate

**Projekte** werden als `.rackplan`-Datei gespeichert (JSON, siehe `schemas/project.schema.json`).
Jedes verbaute Gerät enthält eine Kopie seiner Bibliotheksdaten, damit sich ein Projekt auch auf
einem Mac mit älterer Bibliothek korrekt öffnet. Das Feld `formatVersion` erlaubt spätere Umstellungen.

**Gerätebibliothek**: eine JSON-Datei pro Hersteller unter
`RackplanerKit/Sources/RackplanerKit/Resources/Library/` (siehe `schemas/library.schema.json`).
Neue Hersteller: einfach eine Datei ergänzen, die Tests prüfen eindeutige IDs und gültige Werte.

- `"verified": true`: Höhe, Tiefe und Gewicht stammen aus Herstellerunterlagen (Datenblatt, Bedienungsanleitung,
  Maßblatt). Die Unterlage steht in `source`. Höheneinheiten, die nur aus der Gehäusehöhe abgeleitet sind, stehen in `notes`.
- `"verified": false`: Werte fehlen teilweise oder stammen nicht vom Hersteller (z. B. Händlerseite). `notes` sagt, was noch zu prüfen ist.
- `powerW` ist die maximale Leistungsaufnahme. Wo der Hersteller nur einen Strom angibt, ist die Leistung daraus geschätzt (steht in `notes`).

Für den Prototyp enthält die Bibliothek die rackfähigen Geräte von Sennheiser, Shure und Allen & Heath
(Funkempfänger, In-Ear-Sender, Antennenverteiler, Ladegeräte, dLive-MixRacks, Expander, AHM).

## Stand

Prototyp:

- Geräte aus der Bibliothek per Drag and Drop in die Vorder- oder Rückansicht ziehen (oder mit + einbauen)
- Geräte verschieben (auch zwischen Racks und Seiten), per Kontextmenü umdrehen oder entfernen (⌘⌫)
- Geräte mit halber oder Drittel-Breite sitzen nebeneinander
- Rack-Eigenschaften im Inspektor rechts: Name, Bauform, Höhe, Einbautiefe, Leergewicht des Cases, maximale Zuladung
- Summen für belegte HE, Gewicht und Leistung (mit Strom bei 230 V)
- Warnungen: Gerät zu tief, überlappend, außerhalb des Racks, Zuladung oder 16 A überschritten, fehlende oder ungeprüfte Daten
- PDF-Export (A4 quer): je Rack eine Seite mit Vorder- und Rückansicht, Geräteliste, Summen und Warnungen
