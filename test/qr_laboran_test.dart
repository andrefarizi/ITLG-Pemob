import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itlg_mobile/features/shared/lab_actions.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  testWidgets('QR Presensi Asisten berganti selama dialog terbuka',
      (tester) async {
    var payload = 'ITLG-1234|T:1';
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => labShowQr(
              context,
              title: 'QR Presensi Asisten',
              code: () => payload,
            ),
            child: const Text('Buka'),
          ),
        ),
      ),
    ));
    Finder qr(String data) => find.byWidgetPredicate(
        (w) => w is QrImageView && w.key == ValueKey<String>(data));

    await tester.tap(find.text('Buka'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(qr('ITLG-1234|T:1'), findsOneWidget);

    payload = 'ITLG-1234|T:2';
    await tester.pump(const Duration(seconds: 1));
    expect(qr('ITLG-1234|T:1'), findsNothing);
    expect(qr('ITLG-1234|T:2'), findsOneWidget);

    // Timer harus berhenti setelah dialog ditutup.
    await tester.tap(find.text('Tutup'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.byType(QrImageView), findsNothing);
  });
}
