import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itlg_mobile/features/gyro/widgets/gyro_mascot_view.dart';
import 'package:itlg_mobile/features/gyro/widgets/gyro_style.dart';

void main() {
  testWidgets('pill status tahan mood bolak-balik cepat (Senang ⇄ Kaget)', (
    tester,
  ) async {
    Future<void> show(GyroMood mood) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              Positioned(top: 8, right: 16, child: GyroStatusPill(mood: mood)),
            ],
          ),
        ),
      ),
    );

    // Saat maskot diusap, mood bolak-balik beberapa kali dalam < 200 ms
    // sehingga dua label "Senang" sedang memudar bersamaan.
    for (final mood in [
      GyroMood.pat,
      GyroMood.surprised,
      GyroMood.pat,
      GyroMood.surprised,
      GyroMood.pat,
    ]) {
      await show(mood);
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(tester.takeException(), isNull);

    await tester.pumpAndSettle();
    expect(find.text('Senang'), findsOneWidget);
    // Pill tetap seukuran isinya, tidak melebar menutupi layar.
    expect(tester.getSize(find.byType(GyroStatusPill)).width, lessThan(200));
  });
}
