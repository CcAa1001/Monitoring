part of 'desktop_shell_screen_v2.dart';

class DesktopDashboardOverviewPage extends StatefulWidget {
  const DesktopDashboardOverviewPage({
    super.key,
    required this.items,
    required this.users,
    required this.locations,
    required this.movements,
    required this.pairingSession,
    required this.onStartPairing,
    required this.onDisconnectPairing,
    required this.onBorrow,
    required this.onReturn,
    required this.userRole,
    required this.onEditItem,
    required this.onDeleteItem,
    required this.onViewItemHistory,
  });

  final List<Item> items;
  final List<AppUser> users;
  final List<AllowedLocation> locations;
  final List<MovementRecord> movements;
  final PairingSession? pairingSession;
  final VoidCallback onStartPairing;
  final Future<void> Function() onDisconnectPairing;
  final VoidCallback? onBorrow;
  final VoidCallback? onReturn;
  final UserRole userRole;
  final Future<void> Function({Item? item})? onEditItem;
  final Future<void> Function(Item item)? onDeleteItem;
  final Future<void> Function(Item item) onViewItemHistory;

  @override
  State<DesktopDashboardOverviewPage> createState() => _DesktopDashboardOverviewPageState();
}

enum _StockFilter {
  all('Barang'),
  ready('Tersedia'),
  borrowed('Dipinjam'),
  overdue('Terlambat');

  const _StockFilter(this.label);
  final String label;

  bool matches(Item item) => switch (this) {
    all => true,
    ready => item.status == ItemStatus.available,
    borrowed => item.status == ItemStatus.borrowed,
    overdue => item.isOverdue,
  };
}

class _DesktopDashboardOverviewPageState extends State<DesktopDashboardOverviewPage> {
  bool _equipmentFirst = false;
  _StockFilter _filter = _StockFilter.all;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(_StockFilter filter) {
    setState(() {
      _equipmentFirst = !_equipmentFirst || _filter != filter;
      _filter = _equipmentFirst ? filter : _StockFilter.all;
    });
    _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final ready = items.where(_StockFilter.ready.matches).length;
    final borrowed = items.length - ready;
    final overdue = items.where(_StockFilter.overdue.matches).length;
    final session = widget.pairingSession;
    final connected =
        session?.status == PairingSessionStatus.connected || session?.status == PairingSessionStatus.scanned;
    final counts = {
      _StockFilter.all: (items.length, Icons.inventory_2_outlined),
      _StockFilter.ready: (ready, Icons.check_circle_outline_rounded),
      _StockFilter.borrowed: (borrowed, Icons.north_east_rounded),
      _StockFilter.overdue: (overdue, Icons.access_time_rounded),
    };
    final equipment = _DashboardEquipmentPanel(
      key: ValueKey(_equipmentFirst),
      filter: _filter,
      onFilterChanged: (filter) => setState(() => _filter = filter),
      items: items,
      canManage: widget.onEditItem != null && widget.onDeleteItem != null,
      onEditItem: widget.onEditItem,
      onDeleteItem: widget.onDeleteItem,
      onViewItemHistory: widget.onViewItemHistory,
    );
    final canTransact = widget.userRole != UserRole.viewer;
    final operations = _QrOperations(
      available: ready,
      total: items.length,
      onBorrow: canTransact ? widget.onBorrow : null,
      onReturn: canTransact ? widget.onReturn : null,
    );
    final scanner = _ScannerSummary(
      session: session,
      connected: connected,
      onPair: widget.onStartPairing,
      onDisconnect: widget.onDisconnectPairing,
    );

    return CallbackShortcuts(
      bindings: {
        if (canTransact && widget.onReturn != null)
          const SingleActivator(LogicalKeyboardKey.keyR, alt: true, includeRepeats: false): widget.onReturn!,
        if (canTransact && widget.onBorrow != null)
          const SingleActivator(LogicalKeyboardKey.keyB, alt: true, includeRepeats: false): widget.onBorrow!,
      },
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        child: ListView(
          controller: _scroll,
          children: [
            LayoutBuilder(
              builder: (context, box) {
                if (!canTransact) return operations;
                if (box.maxWidth < 810 || MediaQuery.textScalerOf(context).scale(14) > 18) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [operations, const SizedBox(height: 14), scanner],
                  );
                }
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 19, child: operations),
                      const SizedBox(width: 16),
                      Expanded(flex: 10, child: scanner),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            Material(
              color: Theme.of(context).colorScheme.surface,
              shape: RoundedRectangleBorder(
                side: BorderSide(color: Theme.of(context).dividerColor),
                borderRadius: BorderRadius.circular(14),
              ),
              clipBehavior: Clip.antiAlias,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final entry in counts.entries) ...[
                      if (entry.key != _StockFilter.all)
                        const VerticalDivider(indent: 18, endIndent: 18, width: 1),
                      Expanded(
                        child: _InventoryCount(
                          filter: entry.key,
                          count: entry.value.$1,
                          icon: entry.value.$2,
                          selected: _equipmentFirst && entry.key == _filter,
                          onTap: () => _select(entry.key),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_equipmentFirst) ...[equipment, const SizedBox(height: 16)],
            _DashboardMovementPanel(key: const ValueKey('movements'), movements: widget.movements),
            if (!_equipmentFirst) ...[const SizedBox(height: 16), equipment],
          ],
        ),
      ),
    );
  }
}

class _InventoryCount extends StatelessWidget {
  const _InventoryCount({
    required this.filter,
    required this.count,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final _StockFilter filter;
  final int count;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = switch (filter) {
      _StockFilter.all => dark ? const Color(0xFFB2BFFD) : const Color(0xFF5562B5),
      _StockFilter.ready => theme.colorScheme.primary,
      _StockFilter.borrowed => StatusColors.of(context).borrowed,
      _StockFilter.overdue => StatusColors.of(context).overdue,
    };
    final compact = MediaQuery.sizeOf(context).width < 1100;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          color: selected ? accent.withValues(alpha: .09) : null,
          padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 20, vertical: 16),
          child: Row(
            children: [
              if (!compact) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .10),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: accent, size: 22),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(filter.label),
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '$count',
                      style: TextStyle(
                        color: filter == _StockFilter.overdue && count > 0
                            ? accent
                            : theme.colorScheme.onSurface,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.expand_less_rounded : Icons.chevron_right_rounded,
                size: 19,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardMovementPanel extends StatefulWidget {
  const _DashboardMovementPanel({super.key, required this.movements});

  final List<MovementRecord> movements;

  @override
  State<_DashboardMovementPanel> createState() => _DashboardMovementPanelState();
}

class _DashboardMovementPanelState extends State<_DashboardMovementPanel> {
  final TextEditingController _searchController = TextEditingController();
  String _filter = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<MovementRecord> get _filteredMovements => const InventoryReportService()
      .searchMovements(
        widget.movements,
        query: _searchController.text,
        action: switch (_filter) {
          'Borrow' => MovementAction.borrow,
          'Return' => MovementAction.returnItem,
          _ => null,
        },
      )
      .take(8)
      .toList();

  @override
  Widget build(BuildContext context) {
    final results = _filteredMovements;
    final theme = Theme.of(context);
    final options = {'All': tr('Semua'), 'Return': tr('Kembali'), 'Borrow': tr('Pinjam')};
    final search = TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.search_rounded, size: 20),
        hintText: tr('Cari barang, QR, pelaku...'),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                tooltip: tr('Hapus pencarian'),
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () => setState(_searchController.clear),
              ),
      ),
    );
    final filters = SegmentedButton<String>(
      segments: [for (final opt in options.entries) ButtonSegment(value: opt.key, label: Text(opt.value))],
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        selectedForegroundColor: theme.colorScheme.primary,
        selectedBackgroundColor: theme.colorScheme.primary.withValues(alpha: .1),
        side: BorderSide(color: theme.dividerColor),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        textStyle: const TextStyle(fontFamily: 'Manrope', fontSize: 13, fontWeight: FontWeight.w700),
      ),
      selected: {_filter},
      onSelectionChanged: (value) => setState(() => _filter = value.single),
    );
    return DesktopPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final title = _DashboardPanelHeader(title: tr('Pergerakan terbaru'));
              if (box.maxWidth < 840 || MediaQuery.textScalerOf(context).scale(14) > 16) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title,
                    const SizedBox(height: 12),
                    Wrap(
                      runSpacing: 8,
                      spacing: 12,
                      children: [
                        SizedBox(width: 300, child: search),
                        filters,
                      ],
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: title),
                  SizedBox(width: 286, child: search),
                  const SizedBox(width: 12),
                  filters,
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          const _MovementRow(),
          if (results.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(tr('Tidak ada pergerakan yang cocok dengan pencarian dan filter saat ini.')),
            )
          else
            for (final record in results) _MovementRow(record: record),
        ],
      ),
    );
  }
}

class _MovementRow extends StatelessWidget {
  const _MovementRow({this.record});
  final MovementRecord? record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final row = record;
    final header = row == null;
    final borrow = row?.action == MovementAction.borrow;
    final color = borrow ? StatusColors.of(context).borrowed : StatusColors.of(context).available;
    final small = theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600);
    final body = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurface,
      fontWeight: FontWeight.w600,
    );
    final time = row?.createdAt.toLocal();
    final stamp = time == null
        ? ''
        : DateFormat(
            DateUtils.isSameDay(time, DateTime.now()) ? 'HH:mm' : 'dd MMM, HH:mm',
            dateLocale,
          ).format(time);
    Widget cell(int flex, String label, Widget child, {bool right = false}) => Expanded(
      flex: flex,
      child: Padding(
        padding: EdgeInsets.only(right: right ? 0 : 10),
        child: Align(
          alignment: right ? Alignment.centerRight : Alignment.centerLeft,
          child: header ? Text(tr(label), style: small) : child,
        ),
      ),
    );
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: header ? 10 : 14),
      decoration: BoxDecoration(
        color: header ? theme.colorScheme.onSurface.withValues(alpha: .04) : null,
        border: Border(bottom: BorderSide(color: theme.dividerColor.withValues(alpha: .65))),
      ),
      child: Row(
        children: [
          cell(
            24,
            'Barang & QR',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row?.itemName ?? '', style: body?.copyWith(fontWeight: FontWeight.w800)),
                if (row != null) Text(row.itemQrCode, style: small?.copyWith(fontFamily: 'monospace')),
              ],
            ),
          ),
          cell(
            14,
            'Aksi',
            Row(
              children: [
                Icon(Icons.circle, size: 7, color: color),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    borrow ? tr('Pinjam') : tr('Kembali'),
                    style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          cell(17, 'Pelaku', Text(row?.actorName ?? '', style: body)),
          cell(
            14,
            'Tujuan',
            Tooltip(
              message: row == null ? '' : '${row.fromLocation} → ${row.toLocation}',
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurface.withValues(alpha: .06),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  row?.toLocation ?? '',
                  style: body?.copyWith(fontFamily: 'monospace', fontSize: 12),
                ),
              ),
            ),
          ),
          cell(
            20,
            'Catatan',
            Text(
              (row?.description ?? '').trim().isEmpty ? '—' : row!.description!,
              style: theme.textTheme.bodyMedium,
            ),
          ),
          cell(
            12,
            'Waktu',
            Text(
              stamp,
              textAlign: TextAlign.right,
              style: small?.copyWith(fontFamily: 'monospace'),
            ),
            right: true,
          ),
        ],
      ),
    );
  }
}

class _DashboardEquipmentPanel extends StatefulWidget {
  const _DashboardEquipmentPanel({
    super.key,
    required this.filter,
    required this.onFilterChanged,
    required this.items,
    required this.canManage,
    required this.onEditItem,
    required this.onDeleteItem,
    required this.onViewItemHistory,
  });

  final _StockFilter filter;
  final ValueChanged<_StockFilter> onFilterChanged;
  final List<Item> items;
  final bool canManage;
  final Future<void> Function({Item? item})? onEditItem;
  final Future<void> Function(Item item)? onDeleteItem;
  final Future<void> Function(Item item) onViewItemHistory;

  @override
  State<_DashboardEquipmentPanel> createState() => _DashboardEquipmentPanelState();
}

class _DashboardEquipmentPanelState extends State<_DashboardEquipmentPanel> {
  final TextEditingController _searchController = TextEditingController();
  _StockFilter get _filter => widget.filter;

  @override
  void didUpdateWidget(_DashboardEquipmentPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filter != widget.filter) _limit = 8;
  }

  int _limit = 8;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Item> get _filteredItems {
    final query = _searchController.text.trim().toLowerCase();
    final filtered = widget.items.where(_filter.matches).where((item) {
      if (query.isEmpty) return true;
      return item.name.toLowerCase().contains(query) ||
          item.qrCode.toLowerCase().contains(query) ||
          item.category.toLowerCase().contains(query) ||
          item.currentLocation.toLowerCase().contains(query);
    }).toList();
    if (_filter == _StockFilter.overdue) {
      filtered.sort((a, b) => a.expectedReturnAt!.compareTo(b.expectedReturnAt!));
    }
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final results = _filteredItems;
    return DesktopPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _DashboardPanelHeader(title: '${tr(_filter.label)} · ${results.length}'),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() => _limit = 8),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: tr('Cari barang, QR, kategori, atau lokasi'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 200,
                child: DropdownButtonFormField<_StockFilter>(
                  key: ValueKey(_filter),
                  isExpanded: true,
                  initialValue: _filter,
                  items: [
                    for (final status in _StockFilter.values)
                      DropdownMenuItem(
                        value: status,
                        child: Text(status == _StockFilter.all ? tr('Semua status') : tr(status.label)),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    widget.onFilterChanged(value);
                  },
                  decoration: const InputDecoration(labelText: 'Status'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (results.isEmpty)
            Text(tr('Tidak ada peralatan yang cocok dengan pencarian dan filter saat ini.'))
          else
            ...results.take(_limit).map((item) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DesktopSimpleTile(
                  title: item.name,
                  subtitle: [
                    item.qrCode,
                    item.category,
                    item.currentLocation,
                    if (item.status == ItemStatus.borrowed) ...[
                      if (item.lastBorrowerName != null) item.lastBorrowerName!,
                      if (item.expectedReturnAt != null)
                        tr('Jatuh tempo {date}', {
                          'date': DateFormat(
                            'dd MMM yyyy, HH:mm',
                            dateLocale,
                          ).format(item.expectedReturnAt!.toLocal()),
                        }),
                    ],
                  ].join('  ·  '),
                  status: itemStatusLabel(item),
                  onHistory: () => widget.onViewItemHistory(item),
                  onEdit: widget.canManage ? () => widget.onEditItem?.call(item: item) : null,
                  onDelete: widget.canManage ? () => widget.onDeleteItem?.call(item) : null,
                ),
              );
            }),
          if (results.length > _limit)
            TextButton(
              onPressed: () => setState(() => _limit += 8),
              child: Text(tr('Tampilkan lebih banyak')),
            ),
        ],
      ),
    );
  }
}

class _DashboardPanelHeader extends StatelessWidget {
  const _DashboardPanelHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w800),
    ),
  );
}
