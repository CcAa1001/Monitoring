part of 'desktop_shell_screen_v2.dart';

class DesktopHistoryPage extends StatefulWidget {
  const DesktopHistoryPage({super.key, required this.movements});

  final List<MovementRecord> movements;

  @override
  State<DesktopHistoryPage> createState() => _DesktopHistoryPageState();
}

class _DesktopHistoryPageState extends State<DesktopHistoryPage> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _horizontalScrollController = ScrollController();
  String _filter = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    _horizontalScrollController.dispose();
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
      .toList();

  Future<void> _copyCsv() async {
    final csv = const InventoryReportService().historyCsv(_filteredMovements);
    await Clipboard.setData(ClipboardData(text: csv));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr('CSV riwayat disalin ke clipboard.'))));
  }

  @override
  Widget build(BuildContext context) {
    final formatter = DateFormat('dd MMM yyyy, HH:mm', dateLocale);
    final rows = _filteredMovements;
    return ListView(
      children: <Widget>[
        DesktopSectionHeader(
          title: tr('Riwayat'),
          subtitle: tr('Menampilkan {count} pergerakan terbaru.', {'count': widget.movements.length}),
        ),
        const SizedBox(height: 18),
        DesktopPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search_rounded),
                        hintText: tr('Cari barang, QR, peminjam, lokasi, atau keterangan'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 160,
                    child: DropdownButtonFormField<String>(
                      initialValue: _filter,
                      items: <DropdownMenuItem<String>>[
                        DropdownMenuItem(value: 'All', child: Text(tr('Semua'))),
                        DropdownMenuItem(value: 'Borrow', child: Text(tr('Pinjam'))),
                        DropdownMenuItem(value: 'Return', child: Text(tr('Kembali'))),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _filter = value;
                          });
                        }
                      },
                      decoration: const InputDecoration(labelText: 'Filter'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: _copyCsv,
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('CSV'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: Scrollbar(
                  controller: _horizontalScrollController,
                  thumbVisibility: true,
                  trackVisibility: true,
                  notificationPredicate: (notification) => notification.metrics.axis == Axis.horizontal,
                  child: SingleChildScrollView(
                    controller: _horizontalScrollController,
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 1480),
                      child: DataTable(
                        columnSpacing: 24,
                        columns: <DataColumn>[
                          DataColumn(label: Text(tr('Nama barang'))),
                          const DataColumn(label: Text('QR')),
                          DataColumn(label: Text(tr('Aksi'))),
                          DataColumn(label: Text(tr('Pelaku'))),
                          DataColumn(label: Text(tr('Dari'))),
                          DataColumn(label: Text(tr('Ke'))),
                          DataColumn(label: Text(tr('Waktu'))),
                          DataColumn(label: Text(tr('Keterangan'))),
                        ],
                        rows: rows.map((record) {
                          return DataRow(
                            cells: <DataCell>[
                              DataCell(SizedBox(width: 170, child: Text(record.itemName))),
                              DataCell(Text(record.itemQrCode)),
                              DataCell(
                                Text(record.action == MovementAction.borrow ? tr('Pinjam') : tr('Kembali')),
                              ),
                              DataCell(SizedBox(width: 140, child: Text(record.actorName))),
                              DataCell(SizedBox(width: 120, child: Text(record.fromLocation))),
                              DataCell(SizedBox(width: 120, child: Text(record.toLocation))),
                              DataCell(SizedBox(width: 150, child: Text(formatter.format(record.createdAt)))),
                              DataCell(
                                SizedBox(width: 280, child: Text(record.description ?? '-', softWrap: true)),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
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
