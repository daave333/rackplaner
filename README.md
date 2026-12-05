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
Geräte mit `"verified": false` sind Beispieldaten, deren Maße noch mit dem Datenblatt abgeglichen werden müssen.

## Stand

Grundgerüst: Projekte anlegen, öffnen und speichern, Racks hinzufügen, Geräte aus der Bibliothek
suchen und einbauen, Vorder- und Rückansicht. Als Nächstes (Prototyp): Drag and Drop, Geräte
verschieben und entfernen, Rack-Eigenschaften, PDF-Export.
