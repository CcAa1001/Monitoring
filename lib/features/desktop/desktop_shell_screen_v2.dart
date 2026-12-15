import '../../config/app_config.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../l10n/app_language.dart';
import '../../l10n/language_toggle.dart';
import '../../data/inventory_repository.dart';
import '../../models/allowed_location.dart';
import '../../models/app_user.dart';
import '../../models/item.dart';
import '../../models/item_category.dart';
import '../../models/movement_record.dart';
import '../../models/pairing_session.dart';
import '../../services/inventory_report_service.dart';
import '../../services/print_label.dart' if (dart.library.js_interop) '../../services/print_label_web.dart';
import '../../theme/status_colors.dart';
import '../scan/scan_screen.dart';
import '../workflow/action_flow_screen.dart';
import '../workflow/transaction_queue_screen.dart';

part 'desktop_dashboard_overview_page.dart';
part 'desktop_qr_operations.dart';
part 'desktop_borrow_page.dart';
part 'desktop_return_page.dart';
part 'desktop_reports_page.dart';
part 'desktop_history_page.dart';
part 'desktop_items_page.dart';
part 'desktop_categories_page.dart';
part 'desktop_locations_page.dart';
part 'desktop_users_page.dart';
part 'desktop_roles_page.dart';
part 'desktop_settings_page.dart';
part 'desktop_pairing_dialog.dart';
part 'item_editor_dialog.dart';
part 'category_editor_dialog.dart';
part 'location_editor_dialog.dart';
part 'user_editor_dialog.dart';
part 'user_self_settings_dialog.dart';
part 'item_history_dialog.dart';
part 'role_editor_dialog.dart';
part 'desktop_section_header.dart';
part 'desktop_panel.dart';
part 'desktop_metric_card.dart';
part 'desktop_status_chip.dart';
part 'desktop_simple_tile.dart';
part 'desktop_shell_screen_v2_shell_widgets.dart';

enum DesktopMenuV2 {
  dashboard,
  transactions,
  reports,
  history,
  items,
  categories,
  locations,
  roles,
  users,
  settings,
}

class DesktopShellScreen extends StatefulWidget {
  const DesktopShellScreen({
    super.key,
    required this.repository,
    required this.themeMode,
    required this.onToggleTheme,
    required this.currentUser,
    required this.onLogout,
  });

  final InventoryRepository repository;
  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;
  final AppUser currentUser;
  final VoidCallback onLogout;

  @override
  State<DesktopShellScreen> createState() => _DesktopShellScreenState();
}

class _DesktopShellScreenState extends State<DesktopShellScreen> {
  /// Desktop page content (top bar + panel) is capped at this width and centered.
  static const double _maxContentWidth = 1240;

  DesktopMenuV2 _selectedMenu = DesktopMenuV2.dashboard;
  bool _isSidebarCollapsed = false;
  bool _isLoading = true;
  int _loadRequest = 0;
  int _inventoryVersion = 0;
  int _appliedInventoryVersion = 0;
  bool _pairingDialogOpen = false;
  bool _polling = false;
  String? _loadError;
  PairingSession? _pairingSession;
  Timer? _pairingPoller;
  StreamSubscription<void>? _inventorySubscription;
  List<Item> _items = <Item>[];
  List<MovementRecord> _movements = <MovementRecord>[];
  List<AllowedLocation> _locations = <AllowedLocation>[];
  List<ItemCategory> _categories = <ItemCategory>[];
  List<AppUser> _users = <AppUser>[];
  final List<_RoleDefinition> _roles = <_RoleDefinition>[
    const _RoleDefinition(
      name: 'Admin',
      permissions: <String>[
        'Dasbor',
        'Peminjaman',
        'Pengembalian',
        'Laporan',
        'Riwayat',
        'Barang',
        'Kategori',
        'Lokasi',
        'Peran',
        'Pengguna',
      ],
    ),
    const _RoleDefinition(
      name: 'Operator',
      permissions: <String>['Dasbor', 'Peminjaman', 'Pengembalian', 'Laporan', 'Riwayat', 'Barang'],
    ),
    _RoleDefinition(name: tr('Peninjau'), permissions: <String>['Dasbor', 'Laporan', 'Riwayat']),
  ];
  String? _lastAutoOpenedPairSignature;
  bool _isTransactionScreenOpen = false;
  final _folded = <DesktopMenuV2>{};
  DesktopMenuV2 _group(DesktopMenuV2 menu) => switch (menu) {
    DesktopMenuV2.dashboard => DesktopMenuV2.dashboard,
    DesktopMenuV2.transactions || DesktopMenuV2.history => DesktopMenuV2.transactions,
    DesktopMenuV2.roles || DesktopMenuV2.users || DesktopMenuV2.settings => DesktopMenuV2.roles,
    _ => DesktopMenuV2.items,
  };
  void _navigate(DesktopMenuV2 menu) {
    if (menu == DesktopMenuV2.transactions) {
      final pending = _pairingSession?.pendingScans;
      _openTransaction(
        pending != null && pending.isNotEmpty && pending.first.mode == PairActionMode.returnItem
            ? WorkflowMode.returnItem
            : WorkflowMode.borrow,
      );
    } else {
      setState(() => _selectedMenu = menu);
    }
  }

  late AppUser _displayUser;

  List<DesktopMenuV2> get _visibleMenus => <DesktopMenuV2>[
    DesktopMenuV2.dashboard,
    if (widget.currentUser.role != UserRole.viewer) DesktopMenuV2.transactions,
    DesktopMenuV2.history,
    DesktopMenuV2.items,
    DesktopMenuV2.categories,
    DesktopMenuV2.locations,
    DesktopMenuV2.reports,
    if (widget.currentUser.role == UserRole.admin) DesktopMenuV2.roles,
    if (widget.currentUser.role == UserRole.admin) DesktopMenuV2.users,
  ];

  @override
  void initState() {
    super.initState();
    _displayUser = widget.currentUser;
    _load();
    _inventorySubscription = widget.repository.watchInventoryChanges().listen(
      (_) => _reloadInventory(),
      onError: (_) {},
    );
  }

  /// Silent refresh of items and movements after a realtime change.
  Future<void> _reloadInventory() async {
    final request = ++_inventoryVersion;
    try {
      final (items, movements) = await (
        widget.repository.getItems(),
        widget.repository.getRecentMovements(),
      ).wait;
      if (!mounted || request < _appliedInventoryVersion) return;
      _appliedInventoryVersion = request;
      setState(() {
        _items = items;
        _movements = movements;
      });
    } catch (_) {
      // Keep showing the last known data; the next change or manual reload retries.
    }
  }

  Future<void> _load() async {
    final request = ++_loadRequest;
    final inventoryVersion = ++_inventoryVersion;
    try {
      final (items, movements, locations, categories, users) = await (
        widget.repository.getItems(),
        widget.repository.getRecentMovements(),
        widget.repository.getAllowedLocations(),
        widget.repository.getCategories(),
        widget.repository.getUsers(),
      ).wait;
      if (!mounted || request != _loadRequest) return;
      setState(() {
        if (inventoryVersion > _appliedInventoryVersion) {
          _appliedInventoryVersion = inventoryVersion;
          _items = items;
          _movements = movements;
        }
        _locations = locations;
        _categories = categories;
        _users = users;
        _isLoading = false;
        _loadError = null;
      });
    } catch (_) {
      if (!mounted || request != _loadRequest) return;
      setState(() {
        _isLoading = false;
        _loadError = tr('Tidak dapat terhubung. Coba lagi.');
      });
    }
  }

  Future<void> _startPairing() async {
    if (_pairingDialogOpen || widget.currentUser.role == UserRole.viewer) return;
    _pairingDialogOpen = true;
    try {
      final session = _pairingSession ?? await widget.repository.createPairingSession();
      if (!mounted) return;
      setState(() => _pairingSession = session);
      await _openPairingDialog(session);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('Tidak dapat terhubung. Coba lagi.'))));
      }
    } finally {
      _pairingDialogOpen = false;
      if (mounted) {
        _startPairingPolling();
        await _refreshPairingSession();
      }
    }
  }

  String _pairingPayload(String code) {
    return 'factory-monitoring://pair?code=$code';
  }

  void _startPairingPolling() {
    _pairingPoller?.cancel();
    final code = _pairingSession?.code;
    if (code == null || code.isEmpty) return;

    _pairingPoller = Timer.periodic(const Duration(seconds: 2), (_) => _refreshPairingSession());
  }

  Future<void> _refreshPairingSession() async {
    final code = _pairingSession?.code;
    if (code == null || code.isEmpty) return;

    if (_polling || _isTransactionScreenOpen || _pairingDialogOpen) return;
    _polling = true;
    try {
      final session = await widget.repository.getPairingSession(code);
      if (!mounted || _pairingDialogOpen || session == null || _pairingSession?.code != code) return;
      setState(() => _pairingSession = session);
      await _handlePairingAction(session);
    } catch (_) {
      // Keep the last known session until the next poll.
    } finally {
      _polling = false;
    }
  }

  Future<void> _handlePairingAction(PairingSession session) async {
    if (session.activeMode == null || session.pendingScans.isEmpty) {
      _lastAutoOpenedPairSignature = null;
      return;
    }
    if (_isTransactionScreenOpen || widget.currentUser.role == UserRole.viewer) return;

    final signature =
        '${session.activeMode}:${session.pendingScans.map((entry) => '${entry.qrCode}@${entry.scannedAt}').join('|')}';
    if (_lastAutoOpenedPairSignature == signature || ModalRoute.of(context)?.isCurrent != true) return;
    _lastAutoOpenedPairSignature = signature;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (session.activeMode == PairActionMode.registerItem) {
        final entry = session.pendingScans.isEmpty ? null : session.pendingScans.last;
        if (entry == null) return;
        await _openItemEditor(initialQrCode: entry.qrCode, consumePairingScan: true);
        return;
      }

      await _openTransaction(
        session.activeMode == PairActionMode.borrow ? WorkflowMode.borrow : WorkflowMode.returnItem,
      );
    });
  }

  Future<void> _openPairingDialog(PairingSession session) async {
    await showDialog<void>(
      context: context,
      builder: (_) => DesktopPairingDialog(
        repository: widget.repository,
        initialSession: session,
        payloadBuilder: _pairingPayload,
        onSessionChanged: (updatedSession) {
          if (!mounted) return;
          setState(() {
            _pairingSession = updatedSession;
          });
        },
      ),
    );
  }

  Future<void> _openTransaction(WorkflowMode mode) async {
    if (_isTransactionScreenOpen || widget.currentUser.role == UserRole.viewer) return;
    _isTransactionScreenOpen = true;
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TransactionQueueScreen(
            repository: widget.repository,
            mode: mode,
            borrowerOptions: {
              for (final name in AppConfig.borrowers.split('|'))
                if (name.trim().isNotEmpty) name.trim(),
              if (AppConfig.borrowers.isEmpty)
                for (final user in _users)
                  if (user.isActive && user.name.trim().isNotEmpty) user.name.trim(),
            }.toList(),
            currentUser: widget.currentUser,
            pairingSession: _pairingSession,
          ),
        ),
      );
    } finally {
      _isTransactionScreenOpen = false;
      if (mounted) await _refreshPairingSession();
    }
    if (mounted) await _load();
  }

  Future<void> _openItemEditor({Item? item, String? initialQrCode, bool consumePairingScan = false}) async {
    if (widget.currentUser.role != UserRole.admin) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => ItemEditorDialog(
        repository: widget.repository,
        item: item,
        categories: _categories,
        locations: _locations,
        initialQrCode: initialQrCode,
      ),
    );
    if (saved == true && consumePairingScan && initialQrCode != null && _pairingSession != null) {
      _pairingSession = await widget.repository.consumePairingScan(
        sessionCode: _pairingSession!.code,
        qrCode: initialQrCode,
      );
    }
    await _load();
  }

  Future<void> _disconnectPairing() async {
    final session = _pairingSession;
    if (session == null) return;
    try {
      final cleared = await widget.repository.disconnectPairingSession(sessionCode: session.code);
      if (!mounted) return;
      setState(() {
        _pairingSession = cleared;
        _lastAutoOpenedPairSignature = null;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Periksa sambungan dan selesaikan antrean sebelumnya di PC.'))),
      );
      await _refreshPairingSession();
    }
  }

  Future<void> _deleteItem(Item item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Hapus barang')),
        content: Text(tr('Hapus {name} ({qr}) dari daftar barang?', {'name': item.name, 'qr': item.qrCode})),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('Batal'))),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(tr('Hapus'))),
        ],
      ),
    );

    if (confirmed != true) return;
    await widget.repository.deleteItem(item.id);
    await _load();
  }

  Future<void> _openItemHistory(Item item) async {
    await showDialog<void>(
      context: context,
      builder: (_) => ItemHistoryDialog(
        item: item,
        movements: _movements.where((movement) => movement.itemQrCode == item.qrCode).toList(),
      ),
    );
  }

  Future<void> _openCategoryEditor({ItemCategory? category}) async {
    await showDialog<void>(
      context: context,
      builder: (_) => CategoryEditorDialog(repository: widget.repository, category: category),
    );
    await _load();
  }

  Future<void> _deleteCategory(ItemCategory category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Hapus kategori')),
        content: Text(tr('Hapus {name}?', {'name': category.name})),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('Batal'))),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(tr('Hapus'))),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.repository.deleteCategory(category.id);
    await _load();
  }

  Future<void> _openLocationEditor({AllowedLocation? location}) async {
    await showDialog<void>(
      context: context,
      builder: (_) => LocationEditorDialog(repository: widget.repository, location: location),
    );
    await _load();
  }

  Future<void> _deleteLocation(AllowedLocation location) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Hapus lokasi')),
        content: Text(tr('Hapus {name}?', {'name': location.code})),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('Batal'))),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(tr('Hapus'))),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.repository.deleteLocation(location.id);
    await _load();
  }

  Future<void> _openUserEditor({AppUser? user}) async {
    await showDialog<void>(
      context: context,
      builder: (_) => UserEditorDialog(
        repository: widget.repository,
        user: user,
      ),
    );
    await _load();
  }

  Future<void> _deleteUser(AppUser user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Hapus pengguna')),
        content: Text(tr('Hapus {name} ({badge})?', {'name': user.name, 'badge': user.badgeId})),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('Batal'))),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(tr('Hapus'))),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.repository.deleteUser(user.id);
    await _load();
  }

  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Keluar dari terminal?')),
        content: Text(tr('Aplikasi desktop akan kembali ke layar masuk ruang peralatan.')),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('Batal'))),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(tr('Keluar'))),
        ],
      ),
    );

    if (shouldLogout == true && mounted) {
      widget.onLogout();
    }
  }

  Future<void> _openProfileMenu() async {
    final selection = await showMenu<String>(
      context: context,
      position: const RelativeRect.fromLTRB(1000, 88, 24, 0),
      items: <PopupMenuEntry<String>>[
        if (_displayUser.role != UserRole.admin)
          PopupMenuItem<String>(value: 'settings', child: Text(tr('Pengaturan pengguna'))),
        PopupMenuItem<String>(value: 'logout', child: Text(tr('Keluar'))),
      ],
    );

    if (!mounted || selection == null) return;
    if (selection == 'logout') {
      await _confirmLogout();
      return;
    }
    if (selection == 'settings') {
      await _openUserSettings();
    }
  }

  Future<void> _openUserSettings() async {
    final updatedUser = await showDialog<AppUser>(
      context: context,
      builder: (_) => UserSelfSettingsDialog(user: _displayUser),
    );

    if (updatedUser == null) return;
    await widget.repository.updateUser(updatedUser);
    if (!mounted) return;
    setState(() {
      _displayUser = updatedUser;
    });
    await _load();
  }

  @override
  void dispose() {
    _pairingPoller?.cancel();
    _inventorySubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final compact = MediaQuery.sizeOf(context).width < 1140;
    final collapsed = compact || _isSidebarCollapsed;
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final sidebarBg = Theme.of(context).colorScheme.surface;
    final sidebarWidth = collapsed ? 84.0 : 248.0;

    return Scaffold(
      body: Row(
        children: <Widget>[
          Container(
            width: sidebarWidth,
            decoration: BoxDecoration(
              color: sidebarBg,
              border: Border(right: BorderSide(color: Theme.of(context).dividerColor)),
            ),
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (!collapsed || compact)
                      Container(
                        height: 34,
                        width: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: isDark ? const Color(0xFF353639) : const Color(0xFF242527),
                        ),
                        child: const Text(
                          'M',
                          style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
                        ),
                      ),
                    if (!collapsed) ...[
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Monitoring',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, letterSpacing: -.6),
                        ),
                      ),
                    ],
                    if (!compact)
                      IconButton(
                        onPressed: () => setState(() => _isSidebarCollapsed = !_isSidebarCollapsed),
                        icon: Icon(collapsed ? Icons.menu_rounded : Icons.menu_open_rounded),
                        tooltip: collapsed ? tr('Bentangkan sidebar') : tr('Ciutkan sidebar'),
                      ),
                  ],
                ),
                const Divider(height: 32),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final menu in _visibleMenus) ...[
                          if (!collapsed &&
                              menu != DesktopMenuV2.dashboard &&
                              (menu == _group(menu) ||
                                  (menu == DesktopMenuV2.history &&
                                      widget.currentUser.role == UserRole.viewer)))
                            Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: TextButton(
                                onPressed: () => setState(() {
                                  if (!_folded.remove(_group(menu))) _folded.add(_group(menu));
                                }),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        (switch (_group(menu)) {
                                          DesktopMenuV2.transactions => tr('Operasional QR'),
                                          DesktopMenuV2.items => tr('Inventaris'),
                                          _ => tr('Administrasi'),
                                        }).toUpperCase(),
                                        style: Theme.of(context).textTheme.bodySmall
                                            ?.copyWith(fontSize: 11, letterSpacing: 1),
                                      ),
                                    ),
                                    Icon(
                                      _folded.contains(_group(menu))
                                          ? Icons.chevron_right
                                          : Icons.expand_more,
                                      size: 16,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (collapsed || !_folded.contains(_group(menu)))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: _SidebarItem(
                                selected: _selectedMenu == menu,
                                label: _menuLabel(menu),
                                icon: _menuIcon(menu),
                                collapsed: collapsed,
                                onTap: () => _navigate(menu),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
                const Divider(height: 24),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    const LanguageToggleButton(compact: true),
                    IconButton(
                      onPressed: widget.onToggleTheme,
                      tooltip: tr('Ganti tema'),
                      icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
                    ),
                    IconButton(
                      onPressed: _confirmLogout,
                      tooltip: tr('Keluar'),
                      icon: const Icon(Icons.logout_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              color: bg,
              padding: const EdgeInsets.fromLTRB(24, 24, 28, 28),
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _loadError != null
                  ? _LoadErrorState(message: _loadError!, onRetry: _load)
                  : Column(
                      children: <Widget>[
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                            child: _DesktopTopBar(
                              pageTitle: _selectedMenu == DesktopMenuV2.dashboard
                                  ? tr('Dasbor Ruang Alat')
                                  : _menuLabel(_selectedMenu),
                              user: _displayUser,
                              onOpenProfileMenu: _openProfileMenu,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Expanded(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                              child: _selectedMenu == DesktopMenuV2.dashboard
                                  ? _buildContent(context)
                                  : Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(20),
                                      decoration: BoxDecoration(
                                        color: sidebarBg,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: _buildContent(context),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  String _menuLabel(DesktopMenuV2 menu) {
    switch (menu) {
      case DesktopMenuV2.dashboard:
        return tr('Dasbor');
      case DesktopMenuV2.transactions:
        return tr('Transaksi QR');
      case DesktopMenuV2.reports:
        return tr('Laporan');
      case DesktopMenuV2.history:
        return tr('Riwayat');
      case DesktopMenuV2.items:
        return tr('Barang');
      case DesktopMenuV2.categories:
        return tr('Kategori');
      case DesktopMenuV2.locations:
        return tr('Lokasi');
      case DesktopMenuV2.roles:
        return tr('Peran');
      case DesktopMenuV2.users:
        return tr('Pengguna');
      case DesktopMenuV2.settings:
        return tr('Pengaturan');
    }
  }

  IconData _menuIcon(DesktopMenuV2 menu) {
    switch (menu) {
      case DesktopMenuV2.dashboard:
        return Icons.dashboard_outlined;
      case DesktopMenuV2.transactions:
        return Icons.qr_code_scanner_rounded;
      case DesktopMenuV2.reports:
        return Icons.analytics_outlined;
      case DesktopMenuV2.history:
        return Icons.history_rounded;
      case DesktopMenuV2.items:
        return Icons.inventory_2_outlined;
      case DesktopMenuV2.categories:
        return Icons.category_outlined;
      case DesktopMenuV2.locations:
        return Icons.grid_view_rounded;
      case DesktopMenuV2.roles:
        return Icons.shield_outlined;
      case DesktopMenuV2.users:
        return Icons.people_alt_outlined;
      case DesktopMenuV2.settings:
        return Icons.settings_rounded;
    }
  }

  Widget _buildContent(BuildContext context) {
    final canTransact =
        widget.currentUser.role == UserRole.admin || widget.currentUser.role == UserRole.operator;
    final canManage = widget.currentUser.role == UserRole.admin;
    switch (_selectedMenu) {
      case DesktopMenuV2.dashboard:
        return DesktopDashboardOverviewPage(
          items: _items,
          users: _users,
          locations: _locations,
          movements: _movements,
          pairingSession: _pairingSession,
          onStartPairing: _startPairing,
          onDisconnectPairing: _disconnectPairing,
          onBorrow: canTransact ? () => _openTransaction(WorkflowMode.borrow) : null,
          onReturn: canTransact ? () => _openTransaction(WorkflowMode.returnItem) : null,
          userRole: widget.currentUser.role,
          onEditItem: canManage ? _openItemEditor : null,
          onDeleteItem: canManage ? _deleteItem : null,
          onViewItemHistory: _openItemHistory,
        );
      case DesktopMenuV2.transactions:
        return _QrOperations(
          available: _items.where((i) => i.status == ItemStatus.available).length,
          total: _items.length,
          onBorrow: canTransact ? () => _openTransaction(WorkflowMode.borrow) : null,
          onReturn: canTransact ? () => _openTransaction(WorkflowMode.returnItem) : null,
        );
      case DesktopMenuV2.reports:
        return DesktopReportsPage(items: _items, movements: _movements, users: _users);
      case DesktopMenuV2.history:
        return DesktopHistoryPage(movements: _movements);
      case DesktopMenuV2.items:
        return DesktopItemsPage(
          items: _items,
          canManage: canManage,
          onAdd: () => _openItemEditor(),
          onEdit: _openItemEditor,
          onDelete: _deleteItem,
          onViewHistory: _openItemHistory,
        );
      case DesktopMenuV2.categories:
        return DesktopCategoriesPage(
          categories: _categories,
          canManage: canManage,
          onAdd: () => _openCategoryEditor(),
          onEdit: _openCategoryEditor,
          onDelete: _deleteCategory,
        );
      case DesktopMenuV2.locations:
        return DesktopLocationsPage(
          locations: _locations,
          canManage: canManage,
          onAdd: () => _openLocationEditor(),
          onEdit: _openLocationEditor,
          onDelete: _deleteLocation,
        );
      case DesktopMenuV2.roles:
        return _DesktopRolesPage(roles: _roles, onManageUsers: () => _navigate(DesktopMenuV2.users));
      case DesktopMenuV2.users:
        return DesktopUsersPage(
          users: _users,
          canManage: canManage,
          onAdd: () => _openUserEditor(),
          onEdit: _openUserEditor,
          onDelete: _deleteUser,
        );
      case DesktopMenuV2.settings:
        return DesktopSettingsPage(
          pairingSession: _pairingSession,
          themeMode: widget.themeMode,
          currentUser: widget.currentUser,
          onLogout: _confirmLogout,
        );
    }
  }
}
