import 'package:factory_monitoring_app/features/root/trial_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('trial login stays hidden on network error and wrong dataset, retry succeeds', (tester) async {
    var attempts = 0;
    await tester.pumpWidget(
      TrialGate(
        check: () async {
          if (++attempts == 1) throw Exception('internal technical detail');
          return attempts == 3;
        },
        child: const MaterialApp(home: Text('Login')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Login'), findsNothing);
    expect(find.textContaining('internal technical detail'), findsNothing);
    expect(find.textContaining('koneksi internet'), findsOneWidget);
    await tester.tap(find.text('Periksa lagi'));
    await tester.pumpAndSettle();
    expect(find.textContaining('20 buku'), findsOneWidget);
    expect(find.text('Login'), findsNothing);
    await tester.tap(find.text('Periksa lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Login'), findsOneWidget);
    expect(attempts, 3);
  });
}
