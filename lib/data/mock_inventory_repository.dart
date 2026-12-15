import 'dart:async';

import '../models/allowed_location.dart';
import '../models/app_user.dart';
import '../models/handover.dart';
import '../models/item.dart';
import '../models/item_category.dart';
import '../models/movement_record.dart';
import '../models/pairing_session.dart';
import 'inventory_repository.dart';

class MockInventoryRepository implements InventoryRepository {
  @override
  Future<void> endSession() async {}

  MockInventoryRepository({
    required List<Item> items,
    required List<MovementRecord> movements,
    required List<AllowedLocation> locations,
    required List<ItemCategory> categories,
    required List<AppUser> users,
  }) : _items = items,
       _movements = movements,
       _locations = locations,
       _categories = List.of(categories),
       _users = List.of(users);

  // Local rehearsal only. This dataset mirrors seed_library_test.sql.
  factory MockInventoryRepository.library() {
    const books = [
      ('LIB-BK-001', 'Laskar Pelangi', 'Andrea Hirata', 'RAK A1'),
      ('LIB-BK-002', 'Sang Pemimpi', 'Andrea Hirata', 'RAK A1'),
      ('LIB-BK-003', 'Bumi Manusia', 'Pramoedya Ananta Toer', 'RAK A2'),
      ('LIB-BK-004', 'Anak Semua Bangsa', 'Pramoedya Ananta Toer', 'RAK A2'),
      ('LIB-BK-005', 'Ronggeng Dukuh Paruk', 'Ahmad Tohari', 'RAK A3'),
      ('LIB-BK-006', 'Cantik Itu Luka', 'Eka Kurniawan', 'RAK A3'),
      ('LIB-BK-007', 'Laut Bercerita', 'Leila S. Chudori', 'RAK B1'),
      ('LIB-BK-008', 'Pulang', 'Leila S. Chudori', 'RAK B1'),
      ('LIB-BK-009', 'Negeri 5 Menara', 'Ahmad Fuadi', 'RAK B2'),
      ('LIB-BK-010', 'Perahu Kertas', 'Dee Lestari', 'RAK B2'),
      ('LIB-BK-011', 'Gadis Kretek', 'Ratih Kumala', 'RAK B3'),
      ('LIB-BK-012', 'Saman', 'Ayu Utami', 'RAK B3'),
      ('LIB-BK-013', 'Siti Nurbaya', 'Marah Rusli', 'RAK C1'),
      ('LIB-BK-014', 'Layar Terkembang', 'Sutan Takdir Alisjahbana', 'RAK C1'),
      ('LIB-BK-015', 'Tenggelamnya Kapal Van der Wijck', 'Hamka', 'RAK C2'),
      ('LIB-BK-016', 'Atheis', 'Achdiat K. Mihardja', 'RAK C2'),
      ('LIB-BK-017', 'Burung-Burung Manyar', 'Y.B. Mangunwijaya', 'RAK C3'),
      ('LIB-BK-018', 'Hujan', 'Tere Liye', 'RAK C3'),
      ('LIB-BK-019', 'Ayat-Ayat Cinta', 'Habiburrahman El Shirazy', 'RAK A1'),
      ('LIB-BK-020', 'Filosofi Teras', 'Henry Manampiring', 'RAK B2'),
    ];
    return MockInventoryRepository(
      items: [
        for (final (qr, title, author, rack) in books)
          Item(
            id: qr,
            qrCode: qr,
            name: title,
            category: 'Buku',
            currentLocation: rack,
            status: ItemStatus.available,
            condition: 'Baik',
            notes: 'Penulis: $author',
          ),
      ],
      movements: [],
      locations: [
        for (final code in ['RUANG BACA', 'DIBAWA PULANG', ...books.map((book) => book.$4).toSet()])
          AllowedLocation(
            id: code,
            code: code,
            type: code.startsWith('RAK ') ? LocationType.rack : LocationType.line,
            isActive: true,
          ),
      ],
      categories: [const ItemCategory(id: 'books', name: 'Buku', isActive: true)],
      users: [
        for (final role in UserRole.values)
          AppUser(
            id: role.name,
            name: 'Demo ${role.name}',
            badgeId: role.name,
            role: role,
            password: 'demo',
            isActive: true,
          ),
      ],
    );
  }

  factory MockInventoryRepository.seeded() {
    return MockInventoryRepository(
      items: <Item>[
        const Item(
          id: '1',
          qrCode: 'EQ-0001',
          name: 'Torque Wrench',
          category: 'Mechanical',
          currentLocation: 'RACK 2B',
          status: ItemStatus.available,
          serialNumber: 'TW-2401-A',
          brand: 'Tekiro',
          model: 'TW-120',
          condition: 'Good',
          notes: 'Calibrated for general line maintenance.',
        ),
        Item(
          id: '2',
          qrCode: 'EQ-0002',
          name: 'Digital Caliper',
          category: 'Measurement',
          currentLocation: 'LINE 6',
          status: ItemStatus.borrowed,
          lastBorrowerName: 'Rizky',
          serialNumber: 'CAL-9002',
          brand: 'Mitutoyo',
          model: 'CD-6',
          condition: 'Needs check',
          notes: 'Verify zero point before the next issue.',
          expectedReturnAt: DateTime(2026, 4, 29),
        ),
        const Item(
          id: '3',
          qrCode: 'EQ-0003',
          name: 'Safety Clamp',
          category: 'Fixture',
          currentLocation: 'RACK 5A',
          status: ItemStatus.available,
          serialNumber: 'SC-1138',
          brand: 'Generic',
          model: 'Clamp-L',
          condition: 'Good',
        ),
      ],
      movements: <MovementRecord>[
        MovementRecord(
          id: 'm1',
          itemName: 'Digital Caliper',
          itemQrCode: 'EQ-0002',
          action: MovementAction.borrow,
          actorName: 'Rizky',
          fromLocation: 'RACK 1C',
          toLocation: 'LINE 6',
          createdAt: DateTime.now().subtract(const Duration(minutes: 18)),
        ),
        MovementRecord(
          id: 'm2',
          itemName: 'Torque Wrench',
          itemQrCode: 'EQ-0001',
          action: MovementAction.returnItem,
          actorName: 'Andi',
          fromLocation: 'LINE 2',
          toLocation: 'RACK 2B',
          createdAt: DateTime.now().subtract(const Duration(hours: 2, minutes: 10)),
        ),
      ],
      locations: <AllowedLocation>[
        ...List<AllowedLocation>.generate(
          10,
          (index) => AllowedLocation(
            id: 'line-${index + 1}',
            code: 'LINE ${index + 1}',
            type: LocationType.line,
            isActive: true,
          ),
        ),
        ...<AllowedLocation>[
          const AllowedLocation(id: 'rack-1a', code: 'RACK 1A', type: LocationType.rack, isActive: true),
          const AllowedLocation(id: 'rack-1b', code: 'RACK 1B', type: LocationType.rack, isActive: true),
          const AllowedLocation(id: 'rack-1c', code: 'RACK 1C', type: LocationType.rack, isActive: true),
          const AllowedLocation(id: 'rack-2a', code: 'RACK 2A', type: LocationType.rack, isActive: true),
          const AllowedLocation(id: 'rack-2b', code: 'RACK 2B', type: LocationType.rack, isActive: true),
          const AllowedLocation(id: 'rack-2c', code: 'RACK 2C', type: LocationType.rack, isActive: true),
          const AllowedLocation(id: 'rack-3a', code: 'RACK 3A', type: LocationType.rack, isActive: true),
          const AllowedLocation(id: 'rack-3b', code: 'RACK 3B', type: LocationType.rack, isActive: true),
          const AllowedLocation(id: 'rack-3c', code: 'RACK 3C', type: LocationType.rack, isActive: true),
        ],
      ],
      categories: const <ItemCategory>[
        ItemCategory(id: 'cat-mech', name: 'Mechanical', isActive: true),
        ItemCategory(id: 'cat-measure', name: 'Measurement', isActive: true),
        ItemCategory(id: 'cat-fixture', name: 'Fixture', isActive: true),
      ],
      users: const <AppUser>[
        AppUser(
          id: 'u1',
          name: 'Christhian',
          badgeId: 'ADM001',
          password: 'admin123',
          role: UserRole.admin,
          isActive: true,
        ),
        AppUser(
          id: 'u2',
          name: 'Budi',
          badgeId: 'OPR014',
          password: 'operator123',
          role: UserRole.operator,
          isActive: true,
        ),
        AppUser(
          id: 'u3',
          name: 'Sinta',
          badgeId: 'USR022',
          password: 'viewer123',
          role: UserRole.viewer,
          isActive: true,
        ),
      ],
    );
  }

  final List<Item> _items;
  final List<MovementRecord> _movements;
  final List<AllowedLocation> _locations;
  final List<ItemCategory> _categories;
  final List<AppUser> _users;
  PairingSession? _pairingSession;

  // In-process stand-in for Supabase Realtime: every mutation of items or
  // movements notifies all listeners, mirroring a postgres_changes event.
  final StreamController<void> _inventoryChanges = StreamController<void>.broadcast();

  void _notifyInventoryChanged() {
    // Deliver asynchronously, like a realtime event arriving over the socket.
    scheduleMicrotask(() {
      if (!_inventoryChanges.isClosed) _inventoryChanges.add(null);
    });
  }

  @override
  Stream<void> watchInventoryChanges() => _inventoryChanges.stream;

  @override
  Future<void> addItem(Item item) async {
    _items.insert(0, item);
    _notifyInventoryChanged();
  }

  @override
  Future<void> deleteItem(String itemId) async {
    _items.removeWhere((item) => item.id == itemId);
    _notifyInventoryChanged();
  }

  @override
  Future<void> confirmHandover(Handover batch) async {
    final session = _pairingSession;
    if (batch.station != null &&
        (session == null ||
            session.code != batch.station ||
            session.connectedDeviceName == null ||
            session.pendingScans.any(
              (e) => e.mode != batch.mode || !batch.lines.any((l) => l.item.qrCode == e.qrCode),
            ))) {
      throw StateError('Scan queue changed');
    }
    final staged = <int, Item>{};
    final records = <MovementRecord>[];
    final now = DateTime.now();
    for (final line in batch.lines) {
      final index = _items.indexWhere((i) => i.id == line.item.id);
      if (index < 0 ||
          _items[index].status != line.item.status ||
          _items[index].qrCode != line.item.qrCode ||
          _items[index].updatedAt != line.item.updatedAt ||
          _items[index].currentLocation != line.item.currentLocation ||
          (line.phone && !session!.pendingScans.any((e) => e.qrCode == line.item.qrCode)) ||
          !_locations.any(
            (l) =>
                l.code == line.destination &&
                l.isActive &&
                l.type == (batch.borrow ? LocationType.line : LocationType.rack),
          )) {
        throw StateError('Inventory or destination changed');
      }
      final item = _items[index];
      staged[index] = item.copyWith(
        status: batch.borrow ? ItemStatus.borrowed : ItemStatus.available,
        currentLocation: line.destination,
        updatedAt: now,
        lastBorrowerName: batch.borrower?.trim(),
        clearLastBorrowerName: !batch.borrow,
        expectedReturnAt: batch.due,
        clearExpectedReturnAt: !batch.borrow,
      );
      records.add(
        MovementRecord(
          id: '${now.microsecondsSinceEpoch}-$index',
          itemName: item.name,
          itemQrCode: item.qrCode,
          action: batch.borrow ? MovementAction.borrow : MovementAction.returnItem,
          actorName: batch.borrow ? batch.borrower!.trim() : batch.operatorName,
          fromLocation: item.currentLocation,
          toLocation: line.destination,
          createdAt: now,
          description: line.note,
        ),
      );
    }
    staged.forEach((i, item) => _items[i] = item);
    _movements.insertAll(0, records);
    if (batch.station != null) {
      _pairingSession = PairingSession(
        code: session!.code,
        status: PairingSessionStatus.connected,
        connectedDeviceName: session.connectedDeviceName,
        activeMode: session.activeMode,
      );
    }
    _notifyInventoryChanged();
  }

  @override
  Future<void> borrowItem({
    required Item item,
    required String borrowerName,
    required String destinationLine,
    String? description,
    DateTime? expectedReturnAt,
  }) async {
    final index = _items.indexWhere((element) => element.id == item.id);
    if (index == -1 || _items[index].status != ItemStatus.available) {
      throw StateError('Inventory changed. Refresh before continuing.');
    }

    final updatedItem = _items[index].copyWith(
      currentLocation: destinationLine,
      status: ItemStatus.borrowed,
      lastBorrowerName: borrowerName,
      expectedReturnAt: expectedReturnAt,
      clearExpectedReturnAt: expectedReturnAt == null,
    );

    _items[index] = updatedItem;
    _movements.insert(
      0,
      MovementRecord(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        itemName: item.name,
        itemQrCode: item.qrCode,
        action: MovementAction.borrow,
        actorName: borrowerName,
        fromLocation: item.currentLocation,
        toLocation: destinationLine,
        createdAt: DateTime.now(),
        description: description,
      ),
    );
    _notifyInventoryChanged();
  }

  @override
  Future<Item?> findItemByQr(String qrCode) async {
    try {
      return _items.firstWhere((item) => item.qrCode.toUpperCase() == qrCode.toUpperCase());
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Item>> getItems() async {
    return List<Item>.from(_items);
  }

  @override
  Future<List<AllowedLocation>> getAllowedLocations() async {
    return List<AllowedLocation>.from(_locations);
  }

  @override
  Future<List<MovementRecord>> getRecentMovements() async {
    return List<MovementRecord>.from(_movements);
  }

  @override
  Future<List<AppUser>> getUsers() async {
    return List<AppUser>.from(_users);
  }

  @override
  Future<List<ItemCategory>> getCategories() async {
    return List<ItemCategory>.from(_categories);
  }

  @override
  Future<void> addCategory(ItemCategory category) async {
    _categories.add(category);
  }

  @override
  Future<void> updateCategory(ItemCategory category) async {
    final index = _categories.indexWhere((element) => element.id == category.id);
    if (index == -1) return;
    _categories[index] = category;
  }

  @override
  Future<void> deleteCategory(String categoryId) async {
    _categories.removeWhere((category) => category.id == categoryId);
  }

  @override
  Future<AppUser?> authenticate({required String badgeId, required String password}) async {
    try {
      return _users.firstWhere(
        (user) =>
            user.isActive && user.badgeId.toUpperCase() == badgeId.toUpperCase() && user.password == password,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> updateItem(Item item) async {
    final index = _items.indexWhere((element) => element.id == item.id);
    if (index == -1) return;
    _items[index] = item;
    _notifyInventoryChanged();
  }

  @override
  Future<void> addLocation(AllowedLocation location) async {
    _locations.add(location);
  }

  @override
  Future<void> updateLocation(AllowedLocation location) async {
    final index = _locations.indexWhere((element) => element.id == location.id);
    if (index == -1) return;
    _locations[index] = location;
  }

  @override
  Future<void> deleteLocation(String locationId) async {
    _locations.removeWhere((location) => location.id == locationId);
  }

  @override
  Future<void> addUser(AppUser user) async {
    _users.add(user);
  }

  @override
  Future<void> updateUser(AppUser user) async {
    final index = _users.indexWhere((element) => element.id == user.id);
    if (index == -1) return;
    _users[index] = user.password.isEmpty ? user.copyWith(password: _users[index].password) : user;
  }

  @override
  Future<void> deleteUser(String userId) async {
    _users.removeWhere((user) => user.id == userId);
  }

  @override
  Future<PairingSession> createPairingSession() async {
    _pairingSession = const PairingSession(
      code: 'EQROOM-2417',
      status: PairingSessionStatus.waitingForPhone,
      pendingScans: <PairingScanEntry>[],
    );
    return _pairingSession!;
  }

  @override
  Future<PairingSession?> getPairingSession(String sessionCode) async {
    if (_pairingSession?.code == sessionCode) {
      return _pairingSession;
    }
    return null;
  }

  @override
  Future<PairingSession> setPairingMode({required String sessionCode, required PairActionMode mode}) async {
    final session = _pairingSession?.code == sessionCode ? _pairingSession : null;
    if (session == null) {
      throw Exception('Pairing session not found.');
    }

    if (session.pendingScans.any((e) => e.mode != mode)) throw StateError('Finish queue first');
    _pairingSession = session.copyWith(
      status: session.pendingScans.isEmpty ? PairingSessionStatus.connected : PairingSessionStatus.scanned,
      activeMode: mode,
    );
    return _pairingSession!;
  }

  @override
  Future<PairingSession> connectPhoneToSession({
    required String sessionCode,
    required String deviceName,
  }) async {
    final session = _pairingSession?.code == sessionCode ? _pairingSession : null;
    if (session == null) {
      throw Exception('Pairing session not found.');
    }

    _pairingSession = session.copyWith(
      status: PairingSessionStatus.connected,
      connectedDeviceName: deviceName,
    );
    return _pairingSession!;
  }

  @override
  Future<PairingSession> submitPhoneScan({
    required String sessionCode,
    required String qrCode,
    required PairActionMode mode,
  }) async {
    final session = _pairingSession?.code == sessionCode ? _pairingSession : null;
    if (session == null) {
      throw Exception('Pairing session not found.');
    }

    if (session.connectedDeviceName == null ||
        session.pendingScans.any((e) => e.mode != mode) ||
        (mode != PairActionMode.registerItem &&
            !_items.any((a) => a.qrCode.toUpperCase() == qrCode.toUpperCase()))) {
      throw StateError('Invalid scan');
    }
    if (session.pendingScans.any((e) => e.qrCode.toUpperCase() == qrCode.toUpperCase())) return session;
    final nextScans = <PairingScanEntry>[
      ...session.pendingScans,
      PairingScanEntry(
        qrCode: qrCode,
        mode: mode,
        scannedAt: DateTime.now(),
        scannedBy: session.connectedDeviceName,
      ),
    ];

    _pairingSession = session.copyWith(
      status: PairingSessionStatus.scanned,
      lastScannedQr: qrCode,
      activeMode: mode,
      pendingScans: nextScans,
    );
    return _pairingSession!;
  }

  @override
  Future<PairingSession> consumePairingScan({required String sessionCode, required String qrCode}) async {
    final session = _pairingSession?.code == sessionCode ? _pairingSession : null;
    if (session == null) {
      throw Exception('Pairing session not found.');
    }

    final nextScans = session.pendingScans
        .where((entry) => entry.qrCode.toUpperCase() != qrCode.toUpperCase())
        .toList();

    _pairingSession = PairingSession(
      code: session.code,
      status: nextScans.isEmpty ? PairingSessionStatus.connected : PairingSessionStatus.scanned,
      connectedDeviceName: session.connectedDeviceName,
      lastScannedQr: nextScans.isEmpty ? null : nextScans.last.qrCode,
      activeMode: nextScans.isEmpty ? session.activeMode : nextScans.last.mode,
      pendingScans: nextScans,
    );
    return _pairingSession!;
  }

  @override
  Future<PairingSession> disconnectPairingSession({required String sessionCode}) async {
    final session = _pairingSession?.code == sessionCode ? _pairingSession : null;
    if (session == null) {
      throw Exception('Pairing session not found.');
    }

    if (session.pendingScans.isNotEmpty) throw StateError('Finish queue first');
    _pairingSession = PairingSession(code: session.code, status: PairingSessionStatus.waitingForPhone);
    return _pairingSession!;
  }

  @override
  Future<void> returnItem({
    required Item item,
    required String returnerName,
    required String rackLocation,
    String? description,
  }) async {
    final index = _items.indexWhere((element) => element.id == item.id);
    if (index == -1 || _items[index].status != ItemStatus.borrowed) {
      throw StateError('Inventory changed. Refresh before continuing.');
    }

    final updatedItem = _items[index].copyWith(
      currentLocation: rackLocation,
      status: ItemStatus.available,
      clearLastBorrowerName: true,
      clearExpectedReturnAt: true,
    );

    _items[index] = updatedItem;
    _movements.insert(
      0,
      MovementRecord(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        itemName: item.name,
        itemQrCode: item.qrCode,
        action: MovementAction.returnItem,
        actorName: returnerName,
        fromLocation: item.currentLocation,
        toLocation: rackLocation,
        createdAt: DateTime.now(),
        description: description,
      ),
    );
    _notifyInventoryChanged();
  }
}
