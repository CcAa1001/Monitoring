// Run with dart tool/check_research.dart after flutter pub get.
import 'package:factory_monitoring_app/data/mock_inventory_repository.dart';
import 'package:factory_monitoring_app/models/allowed_location.dart';
import 'package:factory_monitoring_app/models/handover.dart';
import 'package:factory_monitoring_app/models/item.dart';
import 'package:factory_monitoring_app/models/pairing_session.dart';

import 'check_inventory.dart' show check;

Future<void> main() async {
  final books = [
    for (var i = 1; i <= 3; i++)
      Item(
        id: '$i',
        qrCode: 'LIB-BK-00$i',
        name: 'Buku $i',
        category: 'Buku',
        currentLocation: 'RAK A$i',
        status: ItemStatus.available,
        sourceVersion: '2026-12-13T08:00:00.234567+00:00',
      ),
  ];
  final repo = MockInventoryRepository(
    items: [...books],
    movements: [],
    users: [],
    categories: [],
    locations: [
      const AllowedLocation(id: 'read', code: 'RUANG BACA', type: LocationType.line, isActive: true),
      for (final b in books)
        AllowedLocation(id: b.id, code: b.currentLocation, type: LocationType.rack, isActive: true),
    ],
  );
  final station = (await repo.createPairingSession()).code;
  await repo.connectPhoneToSession(sessionCode: station, deviceName: 'Pengawas');
  for (final item in books.take(2)) {
    await repo.submitPhoneScan(sessionCode: station, qrCode: item.qrCode, mode: PairActionMode.borrow);
  }
  Future<int> queued() async => (await repo.getPairingSession(station))!.pendingScans.length;
  check(await queued() == 2, 'T4 lost one of two scans');
  check((await repo.getRecentMovements()).isEmpty, 'T4 committed without workstation');
  final due = endOfLoanDay(DateTime.now().add(const Duration(days: 3)));
  check(due.hour == 23 && due.minute == 59, 'Due date ends at start of day');
  final loan = Handover(
    borrow: true,
    operatorName: 'Petugas',
    borrower: 'P01',
    station: station,
    due: due,
    lines: [for (final b in books) HandoverLine(b, 'RUANG BACA', phone: b != books.last)],
  );
  check(loan.toRpc()['p_rows'][0]['version'] == books.first.sourceVersion, 'Server version was truncated');
  await repo.confirmHandover(loan);
  final borrowed = await repo.getItems();
  check(
    await queued() == 0 &&
        borrowed.every(
          (b) => b.lastBorrowerName == 'P01' && b.expectedReturnAt == due && b.status == ItemStatus.borrowed,
        ),
    'T1',
  );
  final target = await repo.findItemByQr('LIB-BK-002');
  check(target?.currentLocation == 'RUANG BACA' && target?.status == ItemStatus.borrowed, 'T3');
  Handover returns({bool invalid = false}) => Handover(
    borrow: false,
    operatorName: 'Petugas',
    lines: [
      for (final b in borrowed) HandoverLine(b, invalid && b == borrowed.last ? 'INVALID' : 'RAK A${b.id}'),
    ],
  );
  for (final invalid in [loan, returns(invalid: true)]) {
    var failed = false;
    try {
      await repo.confirmHandover(invalid);
    } on StateError {
      failed = true;
    }
    check(failed && (await repo.getRecentMovements()).length == 3, 'Partial or stale write');
    check((await repo.getItems()).every((i) => i.status == ItemStatus.borrowed), 'Partial return');
  }
  await repo.confirmHandover(returns());
  check(
    (await repo.getItems()).every(
      (b) =>
          b.currentLocation == 'RAK A${b.id}' &&
          b.status == ItemStatus.available &&
          b.expectedReturnAt == null,
    ),
    'T2',
  );
  check(
    (await repo.getRecentMovements()).where((m) => m.itemQrCode == target!.qrCode).length == 2,
    'T3 history',
  );
}
