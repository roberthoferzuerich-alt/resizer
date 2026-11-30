import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Benutzerführung'),
        centerTitle: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: const Markdown(
            data: _guideMarkdown,
            selectable: true,
          ),
        ),
      ),
    );
  }
}

const _guideMarkdown = '''
# 📖 Benutzerführung: Web Image Resizer

Willkommen! Diese App wurde entwickelt, um deine Bilder schnell, sicher und webkonform aufzubereiten. Hier erfährst du, wie du alle Funktionen optimal nutzt.

---

## 1. Ein Bild öffnen
* **Per Klick:** Klicke einfach auf das große Feld "Bild auswählen oder hier ablegen", um ein Bild von deiner Festplatte zu wählen.
* **Drag & Drop:** Du kannst auch einfach ein Bild aus deinem Datei-Explorer nehmen und direkt in das App-Fenster ziehen.
* **Menüleiste:** Alternativ findest du oben links unter **Datei > Bild öffnen...** dieselbe Funktion.

## 2. Größe anpassen (Skalieren)
Sobald ein Bild geladen ist, siehst du rechts die aktuellen Abmessungen.
* Trage bei **Breite** oder **Höhe** deinen gewünschten Wert (in Pixeln) ein.
* Solange **"Seitenverhältnis beibehalten"** aktiv ist, passt sich der jeweils andere Wert automatisch an, sodass dein Bild nicht verzerrt wird.

## 3. Zuschneiden (Crop)
Möchtest du nur einen bestimmten Teil des Bildes behalten?
* Klicke direkt im Bild auf **Zuschneiden** oder nutze das Menü **Bearbeiten > Zuschneiden (Crop)**.
* Ziehe den Rahmen über den gewünschten Bereich. Wenn "Seitenverhältnis beibehalten" aktiv ist, bleibt der Rahmen immer proportional zum Originalbild.
* Bestätige mit **Übernehmen**.

## 4. Format & Qualität
* **Export-Format:** Wähle zwischen **JPEG** (ideal für Fotos) und **PNG** (ideal für Grafiken oder transparente Bilder).
* **Qualität (nur bei JPEG):** Für das Web sind Werte zwischen 70% und 85% oft ein optimaler Kompromiss aus geringer Dateigröße und guter Optik.

## 5. Erweiterte Bildeinstellungen (Das Zahnrad-Menü ⚙️)
Klicke oben rechts auf das Zahnrad und dann auf **Einstellungen**, um echte Profi-Funktionen zu aktivieren. Alle hier getroffenen Einstellungen werden **beim Speichern** automatisch im Hintergrund auf das Bild angewendet!

* **Skalierungs-Algorithmus:** Bestimmt, wie das Bild mathematisch vergrößert/verkleinert wird (Bilinear ist ein guter Standard, Bikubisch liefert oft schärfere Ergebnisse).
* **Metadaten (EXIF) entfernen:** *(Empfohlen für das Web!)* Löscht unsichtbare Daten wie GPS-Koordinaten oder Kameramodelle sicher aus der Bilddatei.
* **Schwarz-Weiß Filter (Grayscale):** Wandelt das Bild beim Speichern komplett in Graustufen um.
* **Kontrast leicht anheben:** Gibt flauen Bildern etwas mehr farblichen "Punch".
* **Wasserzeichen-Text:** Trägst du hier etwas ein, wird der Text automatisch als weißes Wasserzeichen mit Schatten unten links in das fertige Bild gebrannt.
* **Dateinamen-Muster:** Hier kannst du bestimmen, wie deine Dateien nach dem Export heißen sollen. Nutze Platzhalter wie `[original]` (der alte Name), `[width]` (Breite) und `[height]` (Höhe).
* **Ziel-Dateigröße (Max KB):** Du brauchst ein Bild zwingend unter z.B. 500 KB? Trag den Wert hier ein. Die App ermittelt beim Speichern automatisch die bestmögliche Kompressionsstufe für deine Zielgröße.

## 6. Bild speichern
Bist du zufrieden? Klicke unten rechts auf den großen Button **Bild Speichern** (oder nutze das Menü **Datei > Webkonform speichern...**). Du wirst gefragt, wo die Datei auf deinem Computer abgelegt werden soll. Fertig!
''';
