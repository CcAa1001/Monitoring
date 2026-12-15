import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_language.dart';
import '../../data/inventory_repository.dart';
import '../../models/app_user.dart';
import '../../models/item.dart';
import '../../models/movement_record.dart';
import '../../theme/status_colors.dart';
import '../pairing/mobile_pair_screen.dart';
import 'mobile_ui.dart';

class MobileMonitoringScreen extends StatefulWidget {
  const MobileMonitoringScreen({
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
  State<MobileMonitoringScreen> createState() => _MobileMonitoringScreenState();
}

/// View-only filter for the Items tab.
enum _ItemFilter { all, available, borrowed, overdue }

class _MobileMonitoringScreenState extends State<MobileMonitoringScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();
  late Future<_MobileData> _future;
  int _request = 0;
  final _detail = ValueNotifier<_MobileData?>(null);
  int _selectedIndex = 0;
  StreamSubscription<void>? _inventorySubscription;
  _ItemFilter _itemFilter = _ItemFilter.all;

  /// Movements tab day filter; null shows every day.
  DateTime? _movementDay;

  @override
  void initState() {
    super.initState();
    _future = _load();
    _inventorySubscription = widget.repository.watchInventoryChanges().listen(
      (_) => _reloadSilently(),
      onError: (_) {},
    );
  }

  @override
  void dispose() {
    _inventorySubscription?.cancel();
    _detail.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// Realtime refresh: fetch first, then swap in the completed data so the
  /// FutureBuilder keeps showing the current list instead of a spinner.
  Future<void> _reloadSilently() async {
    final request = ++_request;
    try {
      final data = await _load();
      if (!mounted || request != _request) return;
      _detail.value = data;
      setState(() {
        _future = Future<_MobileData>.value(data);
      });
    } catch (_) {
      // Keep showing the last known data.
    }
  }

  Future<_MobileData> _load() async {
    final (items, movements) = await (
      widget.repository.getItems(),
      widget.repository.getRecentMovements(),
    ).wait;
    return _MobileData(items: items, movements: movements);
  }

  Future<void> _refresh() async {
    HapticFeedback.selectionClick();
    _request++;
    final future = _load();
    setState(() {
      _future = future;
    });
    try {
      await future;
    } catch (_) {
      // FutureBuilder displays the error and retry action.
    }
  }

  Future<void> _openPairing() async {
    HapticFeedback.mediumImpact();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MobilePairScreen(repository: widget.repository, currentUser: widget.currentUser),
      ),
    );
    if (mounted) await _refresh();
  }

  void _goToTab(int index, {_ItemFilter? filter}) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedIndex = index;
      if (filter != null) _itemFilter = filter;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: mobileTheme(context),
      child: Builder(
        builder: (context) {
          final p = MobilePalette.of(context);
          return Scaffold(
            key: _scaffoldKey,
            backgroundColor: p.page,
            extendBody: true,
            drawer: _MobileMenuDrawer(
              currentUser: widget.currentUser,
              themeMode: widget.themeMode,
              onPair: () async {
                Navigator.of(context).pop();
                await _openPairing();
              },
              onToggleTheme: () {
                Navigator.of(context).pop();
                widget.onToggleTheme();
              },
              onRefresh: () async {
                Navigator.of(context).pop();
                await _refresh();
              },
              onLogout: widget.onLogout,
            ),
            body: MobileBackdrop(
              child: SafeArea(
                bottom: false,
                child: FutureBuilder<_MobileData>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: FilledButton.icon(
                          onPressed: _refresh,
                          icon: const Icon(Icons.refresh_rounded),
                          label: Text(tr('Tidak dapat terhubung. Coba lagi.')),
                        ),
                      );
                    }
                    if (!snapshot.hasData) {
                      return Center(child: CircularProgressIndicator(color: p.primary));
                    }
                    return RefreshIndicator(
                      color: p.primary,
                      onRefresh: _refresh,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(22, 12, 22, 120),
                        children: _buildTab(context, snapshot.data!),
                      ),
                    );
                  },
                ),
              ),
            ),
            bottomNavigationBar: MobileBottomBar(
              selectedIndex: _selectedIndex,
              centerTooltip: tr('Sambungkan pemindai'),
              onCenterTap: _openPairing,
              onSelected: (index) {
                if (index == 3) {
                  _scaffoldKey.currentState?.openDrawer();
                  return;
                }
                _goToTab(index);
              },
              items: <MobileNavItem>[
                MobileNavItem(
                  icon: Icons.home_outlined,
                  selectedIcon: Icons.home_rounded,
                  label: tr('Ringkasan'),
                ),
                MobileNavItem(
                  icon: Icons.inventory_2_outlined,
                  selectedIcon: Icons.inventory_2_rounded,
                  label: tr('Barang'),
                ),
                MobileNavItem(
                  icon: Icons.event_note_outlined,
                  selectedIcon: Icons.event_note_rounded,
                  label: tr('Pergerakan'),
                ),
                MobileNavItem(
                  icon: Icons.person_outline_rounded,
                  selectedIcon: Icons.person_rounded,
                  label: tr('Profil'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _buildTab(BuildContext context, _MobileData data) {
    final query = _searchController.text.trim().toLowerCase();
    switch (_selectedIndex) {
      case 1:
        return _buildItemsTab(context, data, query);
      case 2:
        return _buildMovementsTab(context, data, query);
      default:
        return _buildHomeTab(context, data);
    }
  }

  // ---------------------------------------------------------------- Home tab

  List<Widget> _buildHomeTab(BuildContext context, _MobileData data) {
    final p = MobilePalette.of(context);
    final readyCount = data.items.where((item) => item.status == ItemStatus.available).length;
    final overdueCount = data.items.where((item) => item.isOverdue).length;
    final onLoan = data.items.where((item) => item.status == ItemStatus.borrowed).toList()
      ..sort((a, b) {
        // Overdue first, then the soonest due date, then name.
        if (a.isOverdue != b.isOverdue) return a.isOverdue ? -1 : 1;
        final ad = a.expectedReturnAt;
        final bd = b.expectedReturnAt;
        if (ad != null && bd != null) return ad.compareTo(bd);
        if (ad != null) return -1;
        if (bd != null) return 1;
        return a.name.compareTo(b.name);
      });

    final categories = <String, List<Item>>{};
    for (final item in data.items) {
      final key = item.category.trim().isEmpty ? tr('Tanpa kategori') : item.category.trim();
      categories.putIfAbsent(key, () => <Item>[]).add(item);
    }
    final categoryNames = categories.keys.toList()..sort();

    return <Widget>[
      _HomeHeader(
        user: widget.currentUser,
        overdueCount: overdueCount,
        onAvatarTap: () => _scaffoldKey.currentState?.openDrawer(),
        onBellTap: () => _goToTab(1, filter: _ItemFilter.overdue),
      ),
      const SizedBox(height: 24),
      _HeroCard(
        readyCount: readyCount,
        totalCount: data.items.length,
        overdueCount: overdueCount,
        onViewItems: () => _goToTab(1, filter: _ItemFilter.all),
      ),
      const SizedBox(height: 28),
      SectionTitle(title: tr('Sedang Dipinjam'), count: onLoan.length),
      const SizedBox(height: 14),
      if (onLoan.isEmpty)
        SoftCard(
          child: Row(
            children: <Widget>[
              const IconTile(icon: Icons.check_circle_rounded, tone: MobileTone.blue),
              const SizedBox(width: 14),
              Expanded(
                child: Text(tr('Semua barang ada di rak.'), style: mText(context, 14, color: p.muted)),
              ),
            ],
          ),
        )
      else
        SizedBox(
          height: 128,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: onLoan.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) => _LoanCard(item: onLoan[index]),
          ),
        ),
      const SizedBox(height: 28),
      SectionTitle(title: tr('Kategori'), count: categoryNames.length),
      const SizedBox(height: 14),
      if (categoryNames.isEmpty)
        SoftCard(
          child: Text(tr('Belum ada barang.'), style: mText(context, 14, color: p.muted)),
        )
      else
        ...categoryNames.map(
          (name) => Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _CategoryRow(name: name, items: categories[name]!),
          ),
        ),
      const SizedBox(height: 14),
      SectionTitle(
        title: tr('Pergerakan terbaru'),
        trailing: TextButton(
          onPressed: () => _goToTab(2),
          style: TextButton.styleFrom(
            foregroundColor: p.primary,
            textStyle: mText(context, 13, weight: FontWeight.w500),
          ),
          child: Text(tr('Lihat semua')),
        ),
      ),
      const SizedBox(height: 8),
      if (data.movements.isEmpty)
        SoftCard(
          child: Text(tr('Belum ada pergerakan.'), style: mText(context, 14, color: p.muted)),
        )
      else
        ...data.movements
            .take(3)
            .map(
              (record) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _MovementCard(record: record),
              ),
            ),
    ];
  }

  // --------------------------------------------------------------- Items tab

  List<Widget> _buildItemsTab(BuildContext context, _MobileData data, String query) {
    final p = MobilePalette.of(context);
    final searched = data.items.where((item) {
      if (query.isEmpty) return true;
      return item.name.toLowerCase().contains(query) ||
          item.qrCode.toLowerCase().contains(query) ||
          (item.serialNumber ?? '').toLowerCase().contains(query) ||
          (item.brand ?? '').toLowerCase().contains(query) ||
          (item.model ?? '').toLowerCase().contains(query) ||
          (item.condition ?? '').toLowerCase().contains(query) ||
          item.currentLocation.toLowerCase().contains(query) ||
          item.category.toLowerCase().contains(query);
    }).toList();
    final filteredItems = searched.where((item) {
      switch (_itemFilter) {
        case _ItemFilter.all:
          return true;
        case _ItemFilter.available:
          return item.status == ItemStatus.available;
        case _ItemFilter.borrowed:
          return item.status == ItemStatus.borrowed;
        case _ItemFilter.overdue:
          return item.isOverdue;
      }
    }).toList();

    Widget pill(_ItemFilter filter, String label) => Expanded(
      child: PillChip(
        label: label,
        expand: true,
        selected: _itemFilter == filter,
        onTap: () => setState(() => _itemFilter = filter),
      ),
    );

    return <Widget>[
      MobileTopBar(title: tr('Barang')),
      const SizedBox(height: 12),
      _SearchField(
        controller: _searchController,
        hint: tr('Cari barang, QR, nomor seri, merek, model, kategori, atau lokasi'),
        onChanged: () => setState(() {}),
      ),
      const SizedBox(height: 8),
      // Four equal segments that always fit the width, so every pill stays tappable.
      Row(
        children: <Widget>[
          pill(_ItemFilter.all, tr('Semua')),
          const SizedBox(width: 8),
          pill(_ItemFilter.available, tr('Tersedia')),
          const SizedBox(width: 8),
          pill(_ItemFilter.borrowed, tr('Dipinjam')),
          const SizedBox(width: 8),
          pill(_ItemFilter.overdue, tr('Terlambat')),
        ],
      ),
      const SizedBox(height: 4),
      Text(
        tr('{count} barang ditampilkan', {'count': filteredItems.length}),
        style: mText(context, 12, color: p.muted),
      ),
      const SizedBox(height: 14),
      if (filteredItems.isEmpty)
        SoftCard(
          child: Text(
            query.isNotEmpty
                ? tr(
                    'Belum ada barang yang cocok dengan pencarian. Coba nama barang, kode QR, nomor seri, merek, model, kategori, atau lokasi.',
                  )
                : tr('Tidak ada barang dengan status ini.'),
            style: mText(context, 14, color: p.muted, height: 1.5),
          ),
        )
      else
        ...filteredItems.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: InkWell(
              onTap: () => _itemHistory(item, data),
              child: _ItemCard(item: item),
            ),
          ),
        ),
    ];
  }

  void _itemHistory(Item original, _MobileData data) {
    _detail.value = data;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => ValueListenableBuilder<_MobileData?>(
        valueListenable: _detail,
        builder: (ctx, latest, _) {
          final current = latest ?? data;
          final item = current.items.where((e) => e.id == original.id).firstOrNull;
          if (item == null) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Text(tr('Kode QR tidak ditemukan di sistem.')),
            );
          }
          final history = current.movements.where((e) => e.itemQrCode == item.qrCode).toList();
          return SizedBox(
            height: MediaQuery.sizeOf(ctx).height * .78,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
              children: [
                Text(item.name, style: Theme.of(ctx).textTheme.titleLarge),
                SelectableText(item.qrCode),
                const Divider(height: 24),
                Text(
                  '${itemStatusLabel(item)} · ${item.currentLocation}',
                  style: Theme.of(ctx).textTheme.titleMedium,
                ),
                if (item.lastBorrowerName != null) Text("${tr('Peminjam')}: ${item.lastBorrowerName}"),
                if (item.expectedReturnAt != null)
                  Text(
                    tr('Jatuh tempo {date}', {
                      'date': DateFormat('dd MMM yyyy', dateLocale).format(item.expectedReturnAt!),
                    }),
                  ),
                const SizedBox(height: 20),
                Text(tr('Riwayat pergerakan'), style: Theme.of(ctx).textTheme.titleMedium),
                if (history.isEmpty) Text(tr('Belum ada riwayat pergerakan untuk barang ini.')),
                for (final record in history)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _MovementCard(record: record),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ----------------------------------------------------------- Movements tab

  List<Widget> _buildMovementsTab(BuildContext context, _MobileData data, String query) {
    final p = MobilePalette.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = List<DateTime>.generate(7, (i) => today.subtract(Duration(days: 6 - i)));
    bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

    final filteredMovements = data.movements.where((record) {
      if (_movementDay != null && !sameDay(record.createdAt, _movementDay!)) return false;
      if (query.isEmpty) return true;
      return record.itemName.toLowerCase().contains(query) ||
          record.itemQrCode.toLowerCase().contains(query) ||
          record.actorName.toLowerCase().contains(query) ||
          record.fromLocation.toLowerCase().contains(query) ||
          record.toLocation.toLowerCase().contains(query) ||
          (record.description ?? '').toLowerCase().contains(query);
    }).toList();

    return <Widget>[
      MobileTopBar(title: tr('Pergerakan')),
      const SizedBox(height: 12),
      SizedBox(
        height: 88,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // "All" stays pinned on the left; the days scroll, newest on the right.
            _DayCard(
              topLabel: '',
              mainLabel: tr('Semua'),
              bottomLabel: '',
              selected: _movementDay == null,
              onTap: () => setState(() => _movementDay = null),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ListView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                children: <Widget>[
                  for (final day in days.reversed)
                    Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: _DayCard(
                        topLabel: DateFormat('MMM', dateLocale).format(day),
                        mainLabel: '${day.day}',
                        bottomLabel: sameDay(day, today)
                            ? tr('Hari ini')
                            : DateFormat('EEE', dateLocale).format(day),
                        selected: _movementDay != null && sameDay(day, _movementDay!),
                        onTap: () => setState(() => _movementDay = day),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      _SearchField(
        controller: _searchController,
        hint: tr('Cari barang, pelaku, kode QR, lokasi, atau keterangan'),
        onChanged: () => setState(() {}),
      ),
      const SizedBox(height: 12),
      Text(
        tr('{count} catatan pergerakan yang cocok', {'count': filteredMovements.length}),
        style: mText(context, 12, color: p.muted),
      ),
      const SizedBox(height: 14),
      if (filteredMovements.isEmpty)
        SoftCard(
          child: Text(
            query.isNotEmpty
                ? tr(
                    'Belum ada pergerakan yang cocok dengan pencarian. Coba nama barang, kode QR, pelaku, atau lokasi.',
                  )
                : _movementDay != null
                ? tr('Belum ada pergerakan pada hari ini.')
                : tr('Belum ada pergerakan.'),
            style: mText(context, 14, color: p.muted, height: 1.5),
          ),
        )
      else
        ...filteredMovements.map(
          (record) => Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _MovementCard(record: record),
          ),
        ),
    ];
  }
}

class _MobileData {
  const _MobileData({required this.items, required this.movements});

  final List<Item> items;
  final List<MovementRecord> movements;
}

// ===================================================================== Widgets

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.user,
    required this.overdueCount,
    required this.onAvatarTap,
    required this.onBellTap,
  });

  final AppUser user;
  final int overdueCount;
  final VoidCallback onAvatarTap;
  final VoidCallback onBellTap;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    final overdue = StatusColors.of(context).overdue;
    return Row(
      children: <Widget>[
        Semantics(
          button: true,
          label: tr('Profil'),
          child: InkResponse(
            onTap: onAvatarTap,
            radius: 28,
            child: InitialAvatar(name: user.name),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(tr('Halo!'), style: mText(context, 14, color: p.muted)),
              const SizedBox(height: 2),
              Text(
                user.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: mText(context, 19, weight: FontWeight.w600),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onBellTap,
          tooltip: overdueCount > 0 ? tr('{count} terlambat', {'count': overdueCount}) : tr('Terlambat'),
          icon: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Icon(Icons.notifications_rounded, color: p.ink, size: 26),
              if (overdueCount > 0)
                Positioned(
                  right: -1,
                  top: -1,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: overdue,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.page, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.readyCount, required this.totalCount, required this.overdueCount, required this.onViewItems});
  final int overdueCount;

  final int readyCount;
  final int totalCount;
  final VoidCallback onViewItems;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    final share = totalCount == 0 ? 0.0 : readyCount / totalCount;
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
      decoration: BoxDecoration(
        color: MobilePalette.light.primary,
        borderRadius: BorderRadius.circular(24),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: MobilePalette.light.primary.withValues(alpha: p.isDark ? 0.45 : 0.30),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  tr('{ready} dari {total} barang siap dipinjam', {'ready': readyCount, 'total': totalCount}),
                  style: mText(context, 15, color: p.onPrimary, height: 1.4),
                ),
                const SizedBox(height: 6),
                Text(
                  "${tr('Dipinjam')} ${totalCount - readyCount}  ·  ${tr('Terlambat')} $overdueCount",
                  style: mText(context, 13, color: p.onPrimary, weight: FontWeight.w500),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: onViewItems,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: MobilePalette.light.primary,
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    textStyle: mText(context, 14, weight: FontWeight.w600),
                  ),
                  child: Text(tr('Lihat Barang')),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          RingProgress(
            value: share,
            size: 82,
            stroke: 8,
            color: Colors.white,
            trackColor: Colors.white.withValues(alpha: 0.25),
            labelStyle: mText(context, 15, weight: FontWeight.w500, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _LoanCard extends StatelessWidget {
  const _LoanCard({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    final status = StatusColors.of(context);
    final tone = item.isOverdue || item.isDueSoon ? MobileTone.peach : MobileTone.blue;
    final due = item.expectedReturnAt;
    return Container(
      width: 210,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: tone.background(p), borderRadius: BorderRadius.circular(19)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  item.category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: mText(context, 11, color: p.muted),
                ),
              ),
              IconTile(icon: categoryIcon(item.category), tone: categoryTone(item.category), size: 24),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            item.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: mText(context, 14, weight: FontWeight.w500, height: 1.3),
          ),
          const Spacer(),
          Row(
            children: <Widget>[
              Icon(Icons.place_rounded, size: 14, color: tone.fg),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  item.currentLocation,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: mText(context, 11.5, weight: FontWeight.w500, color: tone.fg),
                ),
              ),
              if (due != null)
                Text(
                  tr('Batas {date}', {'date': DateFormat('d MMM', dateLocale).format(due)}),
                  style: mText(
                    context,
                    11,
                    weight: FontWeight.w500,
                    color: item.isOverdue ? status.overdue : p.muted,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.name, required this.items});

  final String name;
  final List<Item> items;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    final tone = categoryTone(name);
    final available = items.where((item) => item.status == ItemStatus.available).length;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        children: <Widget>[
          IconTile(icon: categoryIcon(name), tone: tone),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: mText(context, 14, weight: FontWeight.w500),
                ),
                const SizedBox(height: 4),
                Text(
                  '${tr('{count} barang', {'count': items.length})} · ${tr('{count} tersedia', {'count': available})}',
                  style: mText(context, 11, color: p.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Tooltip(
            message: tr('{count} tersedia', {'count': available}),
            child: RingProgress(value: items.isEmpty ? 0 : available / items.length, color: tone.fg),
          ),
        ],
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    final statusColor = StatusColors.of(context).color(itemStatusTone(item));
    final due = item.expectedReturnAt;
    final details = <String>[
      item.qrCode,
      if ((item.serialNumber ?? '').isNotEmpty) item.serialNumber!,
      if ((item.brand ?? '').isNotEmpty || (item.model ?? '').isNotEmpty)
        <String>[
          if ((item.brand ?? '').isNotEmpty) item.brand!,
          if ((item.model ?? '').isNotEmpty) item.model!,
        ].join(' '),
    ].join(' · ');
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(item.category, style: mText(context, 11, color: p.muted)),
                    const SizedBox(height: 6),
                    Text(item.name, style: mText(context, 15, weight: FontWeight.w500)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 20),
            ],
          ),
          const SizedBox(height: 6),
          Text(details, style: mText(context, 11.5, color: p.muted)),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Icon(Icons.place_rounded, size: 15, color: p.primary.withValues(alpha: 0.75)),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  due == null
                      ? item.currentLocation
                      : '${item.currentLocation} · ${tr('Batas {date}', {'date': DateFormat('d MMM yyyy', dateLocale).format(due)})}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: mText(context, 12, color: p.primary.withValues(alpha: 0.85)),
                ),
              ),
              const SizedBox(width: 8),
              StatusTag(label: itemStatusLabel(item), color: statusColor),
            ],
          ),
        ],
      ),
    );
  }
}

class _MovementCard extends StatelessWidget {
  const _MovementCard({required this.record});

  final MovementRecord record;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    final status = StatusColors.of(context);
    final isBorrow = record.action == MovementAction.borrow;
    // A borrow leaves the item "borrowed" (amber); a return makes it "available" (green).
    final color = isBorrow ? status.borrowed : status.available;
    final tone = isBorrow ? MobileTone.orange : MobileTone.blue;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(record.actorName, style: mText(context, 11, color: p.muted)),
                    const SizedBox(height: 6),
                    Text(record.itemName, style: mText(context, 15, weight: FontWeight.w500)),
                  ],
                ),
              ),
              IconTile(
                icon: isBorrow ? Icons.north_east_rounded : Icons.south_west_rounded,
                tone: tone,
                size: 26,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${record.fromLocation}  →  ${record.toLocation}',
            style: mText(context, 12, weight: FontWeight.w500),
          ),
          if ((record.description ?? '').isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              record.description!,
              style: mText(context, 12, color: p.muted).copyWith(fontStyle: FontStyle.italic),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Icon(Icons.schedule_rounded, size: 15, color: p.primary.withValues(alpha: 0.75)),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  '${DateFormat('d MMM yyyy, HH:mm', dateLocale).format(record.createdAt)} · QR ${record.itemQrCode}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: mText(context, 12, color: p.primary.withValues(alpha: 0.85)),
                ),
              ),
              const SizedBox(width: 8),
              StatusTag(label: isBorrow ? tr('Pinjam') : tr('Kembali'), color: color),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.topLabel,
    required this.mainLabel,
    required this.bottomLabel,
    required this.selected,
    required this.onTap,
  });

  final String topLabel;
  final String mainLabel;
  final String bottomLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    final fg = selected ? p.onPrimary : p.ink;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? p.primary : p.card,
        borderRadius: BorderRadius.circular(15),
        elevation: 0,
        shadowColor: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minWidth: 64),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              boxShadow: selected
                  ? <BoxShadow>[
                      BoxShadow(
                        color: p.primary.withValues(alpha: 0.30),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : <BoxShadow>[BoxShadow(color: p.cardShadow, blurRadius: 24, offset: const Offset(0, 4))],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (topLabel.isNotEmpty) Text(topLabel, style: mText(context, 11, color: fg)),
                const SizedBox(height: 4),
                Text(
                  mainLabel,
                  style: mText(context, topLabel.isEmpty ? 14 : 19, weight: FontWeight.w600, color: fg),
                ),
                const SizedBox(height: 4),
                if (bottomLabel.isNotEmpty) Text(bottomLabel, style: mText(context, 11, color: fg)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.hint, required this.onChanged});

  final TextEditingController controller;
  final String hint;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    return SoftCard(
      padding: EdgeInsets.zero,
      child: TextField(
        controller: controller,
        onChanged: (_) => onChanged(),
        style: mText(context, 14),
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(Icons.search_rounded, color: p.primary),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                  onPressed: () {
                    controller.clear();
                    onChanged();
                  },
                  icon: Icon(Icons.close_rounded, color: p.muted),
                ),
        ),
      ),
    );
  }
}

class _MobileMenuDrawer extends StatelessWidget {
  const _MobileMenuDrawer({
    required this.currentUser,
    required this.themeMode,
    required this.onPair,
    required this.onToggleTheme,
    required this.onRefresh,
    required this.onLogout,
  });

  final AppUser currentUser;
  final ThemeMode themeMode;
  final VoidCallback onPair;
  final VoidCallback onToggleTheme;
  final VoidCallback onRefresh;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    Widget entry(IconData icon, MobileTone tone, String label, VoidCallback onTap, {Widget? trailing}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SoftCard(
            onTap: onTap,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: <Widget>[
                IconTile(icon: icon, tone: tone),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(label, style: mText(context, 14, weight: FontWeight.w500)),
                ),
                if (trailing != null) trailing,
              ],
            ),
          ),
        );

    return Drawer(
      backgroundColor: p.page,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: p.primary, borderRadius: BorderRadius.circular(24)),
                child: Row(
                  children: <Widget>[
                    InitialAvatar(name: currentUser.name, size: 52),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            currentUser.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: mText(context, 17, weight: FontWeight.w600, color: p.onPrimary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${currentUser.badgeId} · ${currentUser.role.label}',
                            style: mText(context, 12, color: p.onPrimary.withValues(alpha: 0.8)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              entry(Icons.phonelink_setup_rounded, MobileTone.lilac, tr('Sambungkan pemindai'), onPair),
              entry(
                themeMode == ThemeMode.dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                MobileTone.yellow,
                tr('Ganti tema'),
                onToggleTheme,
              ),
              entry(
                Icons.translate_rounded,
                MobileTone.blue,
                tr('Bahasa'),
                toggleAppLanguage,
                trailing: Text(
                  isEnglish ? 'English' : 'Indonesia',
                  style: mText(context, 12, weight: FontWeight.w600, color: p.primary),
                ),
              ),
              entry(Icons.refresh_rounded, MobileTone.orange, tr('Muat ulang data'), onRefresh),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: onLogout,
                icon: const Icon(Icons.logout_rounded),
                label: Text(tr('Keluar')),
                style: OutlinedButton.styleFrom(
                  foregroundColor: StatusColors.of(context).overdue,
                  side: BorderSide(color: StatusColors.of(context).overdue.withValues(alpha: 0.4)),
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  textStyle: mText(context, 15, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
