import 'package:flutter_test/flutter_test.dart';
import 'package:picture_resize/main.dart';

void main() {
  testWidgets('PictureResizeApp renders initial empty state', (tester) async {
    await tester.pumpWidget(const PictureResizeApp());

    expect(find.text('Web Image Resizer'), findsOneWidget);
    expect(find.text('Bild auswählen oder hier ablegen'), findsOneWidget);
    expect(find.text('Datei'), findsOneWidget);
    expect(find.text('Bearbeiten'), findsOneWidget);
    expect(find.text('Hilfe'), findsOneWidget);
  });
}
