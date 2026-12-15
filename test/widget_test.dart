import 'package:factory_monitoring_app/app.dart';
import 'package:factory_monitoring_app/data/mock_inventory_repository.dart';
import 'package:factory_monitoring_app/features/desktop/desktop_shell_screen_v2.dart';
import 'package:factory_monitoring_app/features/root/login_screen.dart';
import 'package:factory_monitoring_app/l10n/app_language.dart';
import 'package:factory_monitoring_app/models/app_user.dart';
import 'package:factory_monitoring_app/models/item.dart';
import 'package:factory_monitoring_app/models/pairing_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/check_inventory.dart' as inventory;
import '../tool/check_research.dart' as research;

import 'package:factory_monitoring_app/features/workflow/transaction_queue_screen.dart';
import 'package:factory_monitoring_app/features/workflow/action_flow_screen.dart';

class _OfflineRepository extends MockInventoryRepository {
  _OfflineRepository() : super(items: [], movements: [], locations: [], categories: [], users: []);

  @override
  Future<AppUser?> authenticate({required String badgeId, required String password}) async {
    throw StateError('offline');
  }
}

void main() {
  test('inventory, movement reports and scanner lifecycle', inventory.main);

  test('paired library tasks and rollback', research.main);

  testWidgets(
    'the operator queue rejects duplicate and unavailable scans',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 850);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = MockInventoryRepository.seeded();
      await tester.pumpWidget(
        MaterialApp(
          home: TransactionQueueScreen(
            repository: repo,
            mode: WorkflowMode.borrow,
            currentUser: (await repo.getUsers())[1],
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> scan(String code) async {
        await tester.enterText(find.byType(TextField).first, code);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
      }

      await scan('UNKNOWN');
      expect(find.text('Kode QR tidak ditemukan di sistem.'), findsOneWidget);
      await scan('EQ-0001');
      await scan('EQ-0001');
      expect(find.text('Antrean · 1'), findsOneWidget);
      expect(find.textContaining('sudah ada di antrean'), findsOneWidget);
      await scan('EQ-0002');
      expect(find.textContaining('1 aset sedang dipinjam.'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Konfirmasi pinjam')).onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
  );

  testWidgets(
    'a wide Android screen still opens the monitoring layout',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MonitoringApp(repository: MockInventoryRepository.seeded()));
      await tester.pumpAndSettle();
      expect(tester.widget<LoginScreen>(find.byType(LoginScreen)).desktop, isFalse);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  for (final size in [const Size(375, 667), const Size(900, 540), const Size(1440, 900)]) {
    testWidgets('sign-in adapts to $size and both languages', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() => appLanguage.value = AppLanguage.id);
      await tester.pumpWidget(MonitoringApp(repository: MockInventoryRepository.seeded()));
      await tester.pumpAndSettle();
      final desktop = size.width >= 900;
      expect(find.text(desktop ? 'Masuk ruang peralatan' : 'Monitoring Peralatan'), findsOneWidget);
      appLanguage.value = AppLanguage.en;
      await tester.pumpAndSettle();
      expect(find.text(desktop ? 'Equipment-room sign in' : 'Equipment Monitoring'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  }

  testWidgets('desk shortcuts, scanner status and movements respond independently', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 880);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await initializeDateFormatting();
    final repo = MockInventoryRepository.seeded();
    final actions = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DesktopDashboardOverviewPage(
            items: await repo.getItems(),
            users: const [],
            locations: const [],
            movements: await repo.getRecentMovements(),
            pairingSession: const PairingSession(code: 'DEMO', status: PairingSessionStatus.waitingForPhone),
            onStartPairing: () => actions.add('pair'),
            onDisconnectPairing: () async {},
            onBorrow: () => actions.add('borrow'),
            onReturn: () => actions.add('return'),
            userRole: UserRole.operator,
            onEditItem: null,
            onDeleteItem: null,
            onViewItemHistory: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Menunggu'), findsOneWidget);
    expect(find.text('Terhubung'), findsNothing);
    await tester.tap(find.text('Lihat QR'));
    await tester.tap(find.text('Pengembalian QR'));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    expect(actions, ['pair', 'return', 'borrow']);
    await tester.enterText(find.byType(TextField).first, 'no-such-item');
    await tester.pumpAndSettle();
    expect(find.textContaining('Tidak ada pergerakan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('overdue drill-down shows the oldest loan first and switches filters', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(980, 760);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await initializeDateFormatting();
    final now = DateTime.now();
    final items = [
      for (final days in [1, 3, -1])
        Item(
          id: '$days',
          qrCode: 'EQ-$days',
          name: 'Loan $days',
          category: 'Meters',
          currentLocation: 'LINE 1',
          status: ItemStatus.borrowed,
          lastBorrowerName: 'Operator',
          expectedReturnAt: now.subtract(Duration(days: days)),
        ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DesktopDashboardOverviewPage(
            items: items,
            users: const [],
            locations: const [],
            movements: const [],
            pairingSession: null,
            onStartPairing: () {},
            onDisconnectPairing: () async {},
            onBorrow: null,
            onReturn: null,
            userRole: UserRole.viewer,
            onEditItem: null,
            onDeleteItem: null,
            onViewItemHistory: (_) async {},
          ),
        ),
      ),
    );
    await tester.tap(find.text('Terlambat').first);
    await tester.pumpAndSettle();
    expect(find.text('Terlambat · 2'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Loan 3')).dy, lessThan(tester.getTopLeft(find.text('Loan 1')).dy));
    expect(find.text('Loan -1'), findsNothing);
    await tester.tap(find.text('Dipinjam').first);
    await tester.pumpAndSettle();
    expect(find.text('Dipinjam · 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed login is recoverable and the password can be revealed', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          repository: _OfflineRepository(),
          onLogin: (_) => fail('Unexpected login'),
          desktop: false,
        ),
      ),
    );
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(find.text('Masukkan ID badge dan kata sandi terlebih dahulu.'), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.first, 'test');
    await tester.enterText(fields.last, 'test');
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();
    expect(tester.widget<TextField>(fields.last).obscureText, isFalse);
    await tester.showKeyboard(fields.last);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Tidak dapat terhubung. Coba lagi.'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
  });
}
