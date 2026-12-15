import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/allowed_location.dart';
import '../models/app_user.dart';
import '../config/app_config.dart';
import '../models/handover.dart';
import '../models/item.dart';
import '../models/item_category.dart';
import '../models/movement_record.dart';
import '../models/pairing_session.dart';
import 'inventory_repository.dart';

class SupabaseInventoryRepository implements InventoryRepository {
  SupabaseInventoryRepository.forClient(this._client, {bool protectedTrial = false})
      : _protectedTrial = protectedTrial;

  final bool _protectedTrial;
  Future<void>? _closing;

  @override
  Future<void> endSession() {
    _actor = null;
    if (!_protectedTrial) return Future.value();
    return _closing ??= _revoke().whenComplete(() => _closing = null);
  }

  Future<void> _revoke() async {
    if (_client.auth.currentSession == null) return;
    try {
      await _client.rpc('monitoring_library_logout').timeout(const Duration(seconds: 6));
    } catch (_) {
      // Keep a failed revocation from carrying the old device session into another login.
      try {
        await _client.auth.signOut().timeout(const Duration(seconds: 6));
      } catch (_) {
        // The client discards its local tokens before contacting the server.
      }
    }
  }

  final SupabaseClient _client;
  String? _actor;

  static Future<SupabaseInventoryRepository> initialize() async {
    await Supabase.initialize(url: AppConfig.supabaseUrl, publishableKey: AppConfig.supabaseAnonKey);

    return SupabaseInventoryRepository.forClient(Supabase.instance.client);
  }

  // Only the operator of a dedicated trial database can install this check.
  Future<bool> trialReady() async {
    return await _client.rpc<bool>('monitoring_library_ready').timeout(const Duration(seconds: 10));
  }

  UserRole _mapUserRole(String? role) {
    switch (role) {
      case 'admin':
        return UserRole.admin;
      case 'operator':
        return UserRole.operator;
      case 'viewer':
      default:
        return UserRole.viewer;
    }
  }

  @override
  Future<void> addItem(Item item) async {
    final created = await _client
        .from('items')
        .insert(<String, dynamic>{
          ..._itemPayload(item),
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .select('id')
        .single();
    await _writeAudit(
      action: 'create',
      entityType: 'item',
      entityId: created['id'].toString(),
      summary: 'Registered ${item.name}',
    );
  }

  @override
  Future<void> updateItem(Item item) async {
    await _client
        .from('items')
        .update(<String, dynamic>{
          ..._itemPayload(item),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', item.id);
    await _writeAudit(
      action: 'update',
      entityType: 'item',
      entityId: item.id,
      summary: 'Updated ${item.name}',
    );
  }

  @override
  Future<void> deleteItem(String itemId) async {
    await _client.from('items').delete().eq('id', itemId);
    await _writeAudit(
      action: 'delete',
      entityType: 'item',
      entityId: itemId,
      summary: 'Deleted item $itemId',
    );
  }

  @override
  Future<void> borrowItem({
    required Item item,
    required String borrowerName,
    required String destinationLine,
    String? description,
    DateTime? expectedReturnAt,
  }) async {
    await _client
        .from('items')
        .update(<String, dynamic>{
          'current_status': 'borrowed',
          'current_location': destinationLine,
          'last_borrower_name': borrowerName,
          'expected_return_at': expectedReturnAt?.toUtc().toIso8601String(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', item.id)
        .eq('current_status', 'available')
        .select('id')
        .single();

    await _client.from('movements').insert(<String, dynamic>{
      'item_id': item.id,
      'action_type': 'borrow',
      'actor_name': borrowerName,
      'from_location': item.currentLocation,
      'to_location': destinationLine,
      'description': description,
    });
    await _writeAudit(
      action: 'borrow',
      entityType: 'item',
      entityId: item.id,
      summary: '${item.name} borrowed to $destinationLine',
    );
  }

  @override
  Future<Item?> findItemByQr(String qrCode) async {
    final response = await _client.from('items').select().eq('qr_code', qrCode).maybeSingle();

    if (response == null) {
      return null;
    }

    return _mapItem(response);
  }

  @override
  Future<List<Item>> getItems() async {
    final response = await _client.from('items').select().order('updated_at', ascending: false);

    return response.map<Item>(_mapItem).toList();
  }

  @override
  Future<List<AllowedLocation>> getAllowedLocations() async {
    final response = await _client.from('allowed_locations').select().order('code');

    return response.map<AllowedLocation>((dynamic row) {
      final map = row as Map<String, dynamic>;
      return AllowedLocation(
        id: map['id'].toString(),
        code: map['code'] as String,
        type: (map['location_type'] as String? ?? 'rack') == 'line' ? LocationType.line : LocationType.rack,
        isActive: map['is_active'] as bool? ?? true,
      );
    }).toList();
  }

  @override
  Future<List<ItemCategory>> getCategories() async {
    try {
      final response = await _client.from('item_categories').select().order('name');

      return response.map<ItemCategory>((dynamic row) {
        final map = row as Map<String, dynamic>;
        return ItemCategory(
          id: map['id'].toString(),
          name: map['name'] as String,
          isActive: map['is_active'] as bool? ?? true,
        );
      }).toList();
    } catch (_) {
      return <ItemCategory>[];
    }
  }

  @override
  Future<void> addCategory(ItemCategory category) async {
    final created = await _client
        .from('item_categories')
        .insert(<String, dynamic>{'name': category.name, 'is_active': category.isActive})
        .select('id')
        .single();
    await _writeAudit(
      action: 'create',
      entityType: 'category',
      entityId: created['id'].toString(),
      summary: 'Created ${category.name}',
    );
  }

  @override
  Future<void> updateCategory(ItemCategory category) async {
    await _client
        .from('item_categories')
        .update(<String, dynamic>{'name': category.name, 'is_active': category.isActive})
        .eq('id', category.id);
    await _writeAudit(
      action: 'update',
      entityType: 'category',
      entityId: category.id,
      summary: 'Updated ${category.name}',
    );
  }

  @override
  Future<void> deleteCategory(String categoryId) async {
    await _client.from('item_categories').delete().eq('id', categoryId);
    await _writeAudit(
      action: 'delete',
      entityType: 'category',
      entityId: categoryId,
      summary: 'Deleted category $categoryId',
    );
  }

  @override
  Future<void> addLocation(AllowedLocation location) async {
    final created = await _client
        .from('allowed_locations')
        .insert(<String, dynamic>{
          'code': location.code,
          'location_type': location.type == LocationType.line ? 'line' : 'rack',
          'is_active': location.isActive,
        })
        .select('id')
        .single();
    await _writeAudit(
      action: 'create',
      entityType: 'location',
      entityId: created['id'].toString(),
      summary: 'Created ${location.code}',
    );
  }

  @override
  Future<void> updateLocation(AllowedLocation location) async {
    await _client
        .from('allowed_locations')
        .update(<String, dynamic>{
          'code': location.code,
          'location_type': location.type == LocationType.line ? 'line' : 'rack',
          'is_active': location.isActive,
        })
        .eq('id', location.id);
    await _writeAudit(
      action: 'update',
      entityType: 'location',
      entityId: location.id,
      summary: 'Updated ${location.code}',
    );
  }

  @override
  Future<void> deleteLocation(String locationId) async {
    await _client.from('allowed_locations').delete().eq('id', locationId);
    await _writeAudit(
      action: 'delete',
      entityType: 'location',
      entityId: locationId,
      summary: 'Deleted location $locationId',
    );
  }

  @override
  Future<List<MovementRecord>> getRecentMovements() async {
    final response = <Map<String, dynamic>>[];
    const pageSize = 500;
    while (true) {
      final page = await _client
          .from('movements')
          .select(
            'id, action_type, actor_name, from_location, to_location, created_at, description, items(name, qr_code)',
          )
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .range(response.length, response.length + pageSize - 1);
      response.addAll(page);
      if (page.length < pageSize) break;
    }

    return response.map<MovementRecord>((dynamic row) {
      final map = row as Map<String, dynamic>;
      final itemMap = (map['items'] as Map<String, dynamic>? ?? <String, dynamic>{});
      final actionType = map['action_type'] as String? ?? 'borrow';

      return MovementRecord(
        id: map['id'].toString(),
        itemName: itemMap['name'] as String? ?? 'Unknown item',
        itemQrCode: itemMap['qr_code'] as String? ?? '-',
        action: actionType == 'return' ? MovementAction.returnItem : MovementAction.borrow,
        actorName: map['actor_name'] as String? ?? '-',
        fromLocation: map['from_location'] as String? ?? '-',
        toLocation: map['to_location'] as String? ?? '-',
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? '')?.toLocal() ?? DateTime.now(),
        description: map['description'] as String?,
      );
    }).toList();
  }

  @override
  Future<List<AppUser>> getUsers() async {
    final response = await _client.from('app_users').select('id,name,badge_id,role,is_active').order('name');

    return response.map<AppUser>((dynamic row) {
      final map = row as Map<String, dynamic>;
      return AppUser(
        id: map['id'].toString(),
        name: map['name'] as String,
        badgeId: map['badge_id'] as String,
        password: '',
        role: _mapUserRole(map['role'] as String?),
        isActive: map['is_active'] as bool? ?? true,
      );
    }).toList();
  }

  @override
  Future<AppUser?> authenticate({required String badgeId, required String password}) async {
    final Map<String, dynamic>? response;
    if (_protectedTrial || AppConfig.libraryTrial) {
      if (_protectedTrial) {
        await _closing;
        if (_client.auth.currentSession == null) {
          await _client.auth.signInAnonymously().timeout(const Duration(seconds: 15));
        }
      }
      // An empty result is a normal login rejection. A singular POST would
      // turn this into HTTP 406, which varies between PostgREST releases.
      final rows = await _client.rpc<List<dynamic>>('monitoring_library_login', params: {
        'p_badge': badgeId,
        'p_password': password,
      });
      response = rows.isEmpty ? null : rows.single as Map<String, dynamic>;
    } else {
      response = await _client
          .from('app_users')
          .select('id,name,badge_id,role,is_active')
          .eq('badge_id', badgeId)
          .eq('password', password)
          .eq('is_active', true)
          .maybeSingle();
    }

    if (response == null) {
      return null;
    }

    _actor = response['name'] as String;
    return AppUser(
      id: response['id'].toString(),
      name: response['name'] as String,
      badgeId: response['badge_id'] as String,
      password: '',
      role: _mapUserRole(response['role'] as String?),
      isActive: response['is_active'] as bool? ?? true,
    );
  }

  @override
  Future<void> addUser(AppUser user) async {
    final created = await _client
        .from('app_users')
        .insert(<String, dynamic>{
          'name': user.name,
          'badge_id': user.badgeId,
          'password': user.password,
          'role': user.role.name,
          'is_active': user.isActive,
        })
        .select('id')
        .single();
    await _writeAudit(
      action: 'create',
      entityType: 'user',
      entityId: created['id'].toString(),
      summary: 'Created ${user.name}',
    );
  }

  @override
  Future<void> updateUser(AppUser user) async {
    await _client
        .from('app_users')
        .update(<String, dynamic>{
          'name': user.name,
          'badge_id': user.badgeId,
          if (user.password.isNotEmpty) 'password': user.password,
          'role': user.role.name,
          'is_active': user.isActive,
        })
        .eq('id', user.id);
    await _writeAudit(
      action: 'update',
      entityType: 'user',
      entityId: user.id,
      summary: 'Updated ${user.name}',
    );
  }

  @override
  Future<void> deleteUser(String userId) async {
    await _client.from('app_users').delete().eq('id', userId);
    await _writeAudit(
      action: 'delete',
      entityType: 'user',
      entityId: userId,
      summary: 'Deleted user $userId',
    );
  }

  @override
  Future<PairingSession> createPairingSession() async {
    final response = await _client
        .from('pairing_sessions')
        .insert(<String, dynamic>{'status': 'waiting'})
        .select()
        .single();

    return PairingSession(
      code: response['code'] as String? ?? 'UNKNOWN',
      status: PairingSessionStatus.waitingForPhone,
    );
  }

  @override
  Future<PairingSession?> getPairingSession(String sessionCode) async {
    final response = await _client.from('pairing_sessions').select().eq('code', sessionCode).maybeSingle();

    if (response == null) {
      return null;
    }

    return _session(response);
  }

  PairingSession _session(Map<String, dynamic> row) {
    final scans = (row['pending_scans'] as List? ?? const []).cast<Map<String, dynamic>>();
    return PairingSession(
      code: row['code'] as String,
      status: _mapSessionStatus(row['status'] as String?),
      connectedDeviceName: row['connected_device_name'] as String?,
      lastScannedQr: row['last_scanned_qr'] as String?,
      activeMode: _mapActionMode(row['active_mode'] as String?),
      pendingScans: [
        for (final scan in scans)
          PairingScanEntry(
            qrCode: scan['qr'] as String,
            mode: _mapActionMode(scan['mode'] as String)!,
            scannedAt: DateTime.parse(scan['at'] as String).toLocal(),
            scannedBy: scan['by'] as String?,
          ),
      ],
    );
  }

  @override
  Future<void> confirmHandover(Handover batch) async {
    final count = await _client.rpc('monitoring_handover', params: batch.toRpc());
    if (count != batch.lines.length) throw StateError('Unexpected handover count');
  }

  Future<PairingSession> _changeQueue(String code, String op, {PairActionMode? mode, String? qr}) async {
    final result = await _client.rpc(
      'monitoring_scan',
      params: {
        'p_code': code,
        'p_op': op,
        'p_qr': qr,
        'p_mode': mode == null ? null : _serializePairActionMode(mode),
      },
    );
    return _session(result as Map<String, dynamic>);
  }

  @override
  Future<PairingSession> setPairingMode({required String sessionCode, required PairActionMode mode}) =>
      _changeQueue(sessionCode, 'mode', mode: mode);

  @override
  Future<PairingSession> connectPhoneToSession({
    required String sessionCode,
    required String deviceName,
  }) async {
    if (_protectedTrial) return _station(sessionCode, true);
    final response = await _client
        .from('pairing_sessions')
        .update(<String, dynamic>{'status': 'connected', 'connected_device_name': deviceName})
        .eq('code', sessionCode)
        .select()
        .single();

    return _session(response);
  }

  @override
  Future<void> returnItem({
    required Item item,
    required String returnerName,
    required String rackLocation,
    String? description,
  }) async {
    await _client
        .from('items')
        .update(<String, dynamic>{
          'current_status': 'available',
          'current_location': rackLocation,
          'last_borrower_name': null,
          'expected_return_at': null,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', item.id)
        .eq('current_status', 'borrowed')
        .select('id')
        .single();

    await _client.from('movements').insert(<String, dynamic>{
      'item_id': item.id,
      'action_type': 'return',
      'actor_name': returnerName,
      'from_location': item.currentLocation,
      'to_location': rackLocation,
      'description': description,
    });
    await _writeAudit(
      action: 'return',
      entityType: 'item',
      entityId: item.id,
      summary: '${item.name} returned to $rackLocation',
    );
  }

  @override
  Future<PairingSession> submitPhoneScan({
    required String sessionCode,
    required String qrCode,
    required PairActionMode mode,
  }) => _changeQueue(sessionCode, 'add', mode: mode, qr: qrCode);

  @override
  Future<PairingSession> consumePairingScan({required String sessionCode, required String qrCode}) =>
      _changeQueue(sessionCode, 'remove', qr: qrCode);

  Future<PairingSession> _station(String code, bool join) async {
    final row = await _client.rpc('monitoring_station', params: {'p_code': code, 'p_join': join});
    return _session(row as Map<String, dynamic>);
  }

  @override
  Future<PairingSession> disconnectPairingSession({required String sessionCode}) async {
    if (_protectedTrial) return _station(sessionCode, false);
    final response = await _client
        .from('pairing_sessions')
        .update(<String, dynamic>{
          'status': 'waiting',
          'connected_device_name': null,
          'last_scanned_qr': null,
          'pending_scans': <dynamic>[],
          'active_mode': null,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('code', sessionCode)
        // Check inside the update so a just-arrived scan is never discarded.
        .eq('pending_scans', '[]')
        .select()
        .single();

    return PairingSession(
      code: response['code'] as String? ?? sessionCode,
      status: _mapSessionStatus(response['status'] as String?),
      pendingScans: const <PairingScanEntry>[],
    );
  }

  Item _mapItem(Map<String, dynamic> map) {
    return Item(
      id: map['id'].toString(),
      qrCode: map['qr_code'] as String? ?? '-',
      name: map['name'] as String? ?? 'Unknown item',
      category: map['category'] as String? ?? 'Uncategorized',
      currentLocation: map['current_location'] as String? ?? '-',
      status: (map['current_status'] as String? ?? 'available') == 'borrowed'
          ? ItemStatus.borrowed
          : ItemStatus.available,
      lastBorrowerName: map['last_borrower_name'] as String?,
      serialNumber: map['serial_number'] as String?,
      brand: map['brand'] as String?,
      model: map['model'] as String?,
      condition: map['condition'] as String?,
      imageUrl: map['image_url'] as String?,
      manualUrl: map['manual_url'] as String?,
      notes: map['notes'] as String?,
      expectedReturnAt: DateTime.tryParse(map['expected_return_at'] as String? ?? '')?.toLocal(),
      createdAt: DateTime.tryParse(map['created_at'] as String? ?? '')?.toLocal(),
      sourceVersion: map['updated_at'] as String?,
      updatedAt: DateTime.tryParse(map['updated_at'] as String? ?? '')?.toLocal(),
    );
  }

  Map<String, dynamic> _itemPayload(Item item) {
    return <String, dynamic>{
      'qr_code': item.qrCode,
      'name': item.name,
      'category': item.category,
      'current_status': item.status == ItemStatus.borrowed ? 'borrowed' : 'available',
      'current_location': item.currentLocation,
      'last_borrower_name': item.lastBorrowerName,
      'serial_number': item.serialNumber,
      'brand': item.brand,
      'model': item.model,
      'condition': item.condition,
      'image_url': item.imageUrl,
      'manual_url': item.manualUrl,
      'notes': item.notes,
      'expected_return_at': item.expectedReturnAt?.toUtc().toIso8601String(),
    };
  }

  int _realtimeChannelCounter = 0;

  @override
  Stream<void> watchInventoryChanges() {
    late final StreamController<void> controller;
    RealtimeChannel? channel;
    Timer? debounce;

    void notify() {
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 300), () {
        if (!controller.isClosed) controller.add(null);
      });
    }

    controller = StreamController<void>(
      onListen: () {
        _realtimeChannelCounter++;
        final topic = 'inventory-changes-${DateTime.now().microsecondsSinceEpoch}-$_realtimeChannelCounter';
        channel = _client
            .channel(topic)
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'items',
              callback: (_) => notify(),
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'movements',
              callback: (_) => notify(),
            )
            .subscribe((status, _) {
              // Catch up if an update occurred while the socket was reconnecting.
              if (status == RealtimeSubscribeStatus.subscribed && controller.hasListener) notify();
            });
      },
      onCancel: () async {
        debounce?.cancel();
        final active = channel;
        channel = null;
        if (active != null) {
          await _client.removeChannel(active);
        }
      },
    );

    return controller.stream;
  }

  Future<void> _writeAudit({
    required String action,
    required String entityType,
    required String entityId,
    required String summary,
  }) async {
    try {
      await _client.from('audit_logs').insert(<String, dynamic>{
        'actor_name': _actor,
        'action': action,
        'entity_type': entityType,
        'entity_id': entityId,
        'summary': summary,
      });
    } catch (_) {
      // Audit logging is best-effort until the production migration is applied.
    }
  }

  PairingSessionStatus _mapSessionStatus(String? status) {
    switch (status) {
      case 'scanned':
        return PairingSessionStatus.scanned;
      case 'connected':
        return PairingSessionStatus.connected;
      case 'waiting':
        return PairingSessionStatus.waitingForPhone;
      default:
        return PairingSessionStatus.idle;
    }
  }

  PairActionMode? _mapActionMode(String? mode) {
    switch (mode) {
      case 'borrow':
        return PairActionMode.borrow;
      case 'return':
        return PairActionMode.returnItem;
      case 'register':
        return PairActionMode.registerItem;
      default:
        return null;
    }
  }

  String _serializePairActionMode(PairActionMode mode) {
    switch (mode) {
      case PairActionMode.borrow:
        return 'borrow';
      case PairActionMode.returnItem:
        return 'return';
      case PairActionMode.registerItem:
        return 'register';
    }
  }
}
