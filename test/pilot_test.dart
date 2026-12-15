import 'dart:async';

import 'package:factory_monitoring_app/data/mock_inventory_repository.dart';
import 'package:factory_monitoring_app/features/mobile/mobile_monitoring_screen.dart';
import 'package:factory_monitoring_app/features/workflow/action_flow_screen.dart';
import 'package:factory_monitoring_app/features/workflow/transaction_queue_screen.dart';
import 'package:factory_monitoring_app/models/handover.dart';
import 'package:factory_monitoring_app/models/pairing_session.dart';
import 'package:factory_monitoring_app/models/item.dart';
import 'package:factory_monitoring_app/models/app_user.dart';
import 'package:factory_monitoring_app/services/scan_queue.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting());
  test('camera and keyboard preserve order through a slow read and a failed read', () async {
    final queue = ScanQueue();
    final first = Completer<bool>();
    final received = <int>[];
    expect(queue.acceptFrame('A'), isTrue);
    expect(queue.acceptFrame('A'), isFalse);
    expect(queue.acceptFrame('B'), isTrue);
    queue.retryFrame();
    expect(queue.acceptFrame('B'), isTrue);
    final work = [
      for (var i = 0; i < 100; i++)
        queue
            .add(() async {
              received.add(i);
              if (i == 0) return first.future;
              if (i == 1) throw StateError('offline');
              return true;
            })
            .catchError((_) => false),
    ];
    await Future<void>.delayed(Duration.zero);
    expect(received, [0]);
    expect(queue.pending, 100);
    first.complete(true);
    expect((await Future.wait(work)).where((ok) => !ok).length, 1);
    expect(received, List.generate(100, (index) => index));
    expect(queue.pending, 0);
  });

  testWidgets(
    'T1 and T2 use chips and one confirmation for each group of three books',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1366, 768);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = MockInventoryRepository.library();
      final operator = (await repo.getUsers()).firstWhere((user) => user.role == UserRole.operator);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Column(
                children: [
                  for (final mode in WorkflowMode.values)
                    TextButton(
                      onPressed: () => Navigator.push(
                        ctx,
                        MaterialPageRoute<void>(
                          builder: (_) => TransactionQueueScreen(
                            repository: repo,
                            mode: mode,
                            currentUser: operator,
                            borrowerOptions: const ['P01', 'P02', 'P03'],
                          ),
                        ),
                      ),
                      child: Text(mode.name),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      Future<void> press(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> scanThree(WorkflowMode mode) async {
        await press(find.text(mode.name));
        for (final number in [1, 3, 5]) {
          await tester.enterText(find.byType(TextField).first, 'LIB-BK-00$number');
          if (number == 5) {
            await tester.testTextInput.receiveAction(TextInputAction.done);
          } else {
            await tester.sendKeyEvent(
              number == 1 ? LogicalKeyboardKey.enter : LogicalKeyboardKey.numpadEnter,
            );
          }
          await tester.pump();
          final field = tester.widget<TextField>(find.byType(TextField).first);
          expect(field.focusNode!.hasFocus, isTrue);
          expect(field.controller!.text, isEmpty);
        }
        await tester.pumpAndSettle();
        expect(find.text('Antrean · 3'), findsOneWidget);
      }

      await press(find.text(WorkflowMode.borrow.name));
      await tester.enterText(find.byType(TextField).first, 'LIB-BK-001');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await press(find.byTooltip('Hapus dari antrean'));
      expect(find.text('Urungkan'), findsOneWidget);
      await press(find.byTooltip('Tutup transaksi'));
      expect(find.text('Urungkan'), findsNothing);

      await scanThree(WorkflowMode.borrow);
      await press(find.text('P01'));
      await press(find.text('Besok'));
      expect(
        tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Konfirmasi pinjam')).onPressed,
        isNull,
      );
      await press(find.text('RUANG BACA'));
      await press(find.text('Konfirmasi pinjam'));
      expect(find.text('Transaksi peminjaman disimpan untuk 3 barang.'), findsOneWidget);
      expect((await repo.getRecentMovements()).length, 3);
      final loans = (await repo.getItems()).where((book) => book.status == ItemStatus.borrowed);
      expect(loans.length, 3);
      expect(
        loans.every((book) => book.lastBorrowerName == 'P01' && book.currentLocation == 'RUANG BACA'),
        isTrue,
      );
      expect(loans.map((book) => book.expectedReturnAt).toSet().length, 1);
      await scanThree(WorkflowMode.returnItem);
      for (var i = 0; i < 3; i++) {
        expect(
          tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Konfirmasi kembali')).onPressed,
          isNull,
        );
        await press(find.widgetWithText(ChoiceChip, 'RAK A${i + 1}').at(i));
      }
      await press(find.text('Konfirmasi kembali'));
      expect(find.text('Transaksi pengembalian disimpan untuk 3 barang.'), findsOneWidget);
      expect((await repo.getRecentMovements()).length, 6);
      for (var i = 0; i < 3; i++) {
        final book = (await repo.findItemByQr('LIB-BK-00${2 * i + 1}'))!;
        expect(book.status, ItemStatus.available);
        expect(book.currentLocation, 'RAK A${i + 1}');
        expect(book.expectedReturnAt, isNull);
      }
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
  );

  testWidgets(
    'T3 supervisor sees a new loan while detail is open',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = MockInventoryRepository.library();
      await tester.pumpWidget(
        MaterialApp(
          home: MobileMonitoringScreen(
            repository: repo,
            themeMode: ThemeMode.light,
            onToggleTheme: () {},
            onLogout: () {},
            currentUser: (await repo.getUsers()).firstWhere((u) => u.role == UserRole.viewer),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Barang').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'bumi manusia');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bumi Manusia').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('· RAK A2'), findsWidgets);
      final item = (await repo.findItemByQr('LIB-BK-003'))!;
      await repo.confirmHandover(
        Handover(
          borrow: true,
          operatorName: 'Desk',
          borrower: 'P01',
          due: DateTime.now().add(const Duration(days: 1)),
          lines: [HandoverLine(item, 'RUANG BACA')],
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.textContaining('· RUANG BACA'), findsWidgets);
      expect(find.text('Konfirmasi pinjam'), findsNothing);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'T4 two phone scans appear at the desk and removing one preserves the other',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = MockInventoryRepository.library();
      final original = await repo.createPairingSession();
      final connected = await repo.connectPhoneToSession(sessionCode: original.code, deviceName: 'Viewer A');
      final operator = (await repo.getUsers()).firstWhere((u) => u.role == UserRole.operator);
      await tester.pumpWidget(
        MaterialApp(
          home: TransactionQueueScreen(
            repository: repo,
            mode: WorkflowMode.borrow,
            currentUser: operator,
            pairingSession: connected,
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final qr in ['LIB-BK-002', 'LIB-BK-004']) {
        await repo.submitPhoneScan(sessionCode: original.code, qrCode: qr, mode: PairActionMode.borrow);
      }
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Antrean · 2'), findsOneWidget);
      expect(find.text('Sang Pemimpi'), findsOneWidget);
      expect(find.text('Anak Semua Bangsa'), findsOneWidget);
      await tester.tap(find.byTooltip('Hapus dari antrean').first);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Antrean · 1'), findsOneWidget);
      expect((await repo.getPairingSession(original.code))!.pendingScans.single.qrCode, 'LIB-BK-004');
      expect(await repo.getRecentMovements(), isEmpty);
      expect((await repo.getItems()).every((i) => i.status == ItemStatus.available), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
  );
}
