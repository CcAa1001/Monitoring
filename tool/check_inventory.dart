// Run without a database, browser or Flutter engine using dart tool/check_inventory.dart.
import 'package:factory_monitoring_app/data/mock_inventory_repository.dart';
import 'package:factory_monitoring_app/models/item.dart';
import 'package:factory_monitoring_app/models/movement_record.dart';
import 'package:factory_monitoring_app/models/pairing_session.dart';
import 'package:factory_monitoring_app/services/inventory_report_service.dart';

void check(bool condition, String message) {
  if (!condition) throw StateError(message);
}

Future<void> main() async {
  final repo = MockInventoryRepository.seeded();
  const reports = InventoryReportService();
  final start = await repo.getItems();
  final item = start.firstWhere((item) => item.status == ItemStatus.available);
  final now = DateTime.utc(2026, 1, 1);
  final due = now.add(const Duration(hours: 24));
  final before = (await repo.getRecentMovements()).length;
  final updates = repo.watchInventoryChanges().take(2).toList().timeout(const Duration(seconds: 3));
  Future<void> borrow() => repo.borrowItem(
    item: item,
    borrowerName: 'Operator',
    destinationLine: 'LINE 1',
    description: 'Cart, "blue"',
    expectedReturnAt: due,
  );
  await borrow();
  final loan = (await repo.findItemByQr(item.qrCode))!;
  check(loan.status == ItemStatus.borrowed && loan.currentLocation == 'LINE 1', 'Loan missing');
  check(loan.dueSoonAt(now), 'Exactly 24 hours must be included');
  check(!loan.dueSoonAt(now.subtract(const Duration(minutes: 1))), 'More than 24 hours must be excluded');
  check(!loan.dueSoonAt(due.add(const Duration(seconds: 1))), 'Overdue must be excluded');
  check(reports.readyCount(await repo.getItems()) == reports.readyCount(start) - 1, 'Availability mismatch');
  var rejected = false;
  try {
    await borrow();
  } on StateError {
    rejected = true;
  }
  check(rejected, 'Stale loan was accepted');
  await repo.returnItem(item: loan, returnerName: 'Operator', rackLocation: item.currentLocation);
  final restored = (await repo.findItemByQr(item.qrCode))!;
  check(
    restored.status == ItemStatus.available &&
        restored.expectedReturnAt == null &&
        restored.lastBorrowerName == null,
    'Return did not clear loan',
  );
  await updates;
  final history = await repo.getRecentMovements();
  check(history.length == before + 2, 'Unexpected movement count');
  check(reports.historyCsv(history).contains(item.qrCode), 'Missing report row');
  final matches = reports.searchMovements(history, query: '  BLUE ', action: MovementAction.borrow).toList();
  check(matches.length == 1 && matches.single.itemQrCode == item.qrCode, 'History search mismatch');
  check(reports.historyCsv(matches).contains('"Cart, ""blue"""'), 'CSV escaping failed');
  final session = await repo.createPairingSession();
  await repo.connectPhoneToSession(sessionCode: session.code, deviceName: 'Scanner');
  for (final qr in [item.qrCode, item.qrCode.toLowerCase()]) {
    await repo.submitPhoneScan(sessionCode: session.code, qrCode: qr, mode: PairActionMode.borrow);
  }
  final scanned = (await repo.getPairingSession(session.code))!;
  check(scanned.pendingScans.length == 1, 'Duplicate scan');
  var refused = false;
  try {
    await repo.disconnectPairingSession(sessionCode: session.code);
  } on StateError {
    refused = true;
  }
  check(
    refused && (await repo.getPairingSession(session.code))!.pendingScans.length == 1,
    'Disconnect discarded an outstanding scan',
  );
  await repo.consumePairingScan(sessionCode: session.code, qrCode: item.qrCode);
  await repo.disconnectPairingSession(sessionCode: session.code);
  final reset = (await repo.getPairingSession(session.code))!;
  check(
    reset.status == PairingSessionStatus.waitingForPhone &&
        reset.activeMode == null &&
        reset.pendingScans.isEmpty &&
        reset.connectedDeviceName == null &&
        reset.lastScannedQr == null,
    'Disconnected scanner state persisted',
  );
}
