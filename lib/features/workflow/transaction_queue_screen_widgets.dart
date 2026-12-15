part of 'transaction_queue_screen.dart';

class _QueuedItemDraft {
  _QueuedItemDraft({required this.item, required this.fromPairing});
  final Item item;
  bool fromPairing;
  final descriptionController = TextEditingController();
  String? selectedLocation;
  void dispose() => descriptionController.dispose();
}

extension _DeskView on _TransactionQueueScreenState {
  Widget _desk(BuildContext context, List<AllowedLocation> locations) {
    final colors = Theme.of(context).colorScheme;
    final options = locations
        .where((l) => l.type == (_isBorrow ? LocationType.line : LocationType.rack))
        .map((l) => l.code)
        .toSet();
    final busy = _reading || _removing.isNotEmpty;
    final hint = _blockedReason;
    final toolbar = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: true, label: Text(tr('Pinjam'))),
            ButtonSegment(value: false, label: Text(tr('Kembali'))),
          ],
          selected: {_isBorrow},
          onSelectionChanged: busy || _drafts.isNotEmpty
              ? null
              : (values) {
                  _changeMode(values.first);
                },
        ),
        OutlinedButton.icon(
          onPressed: busy ? null : _scanItemFromDesktop,
          icon: const Icon(Icons.qr_code_scanner),
          label: Text(tr('Pindai di PC ini')),
        ),
      ],
    );
    final queue = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        toolbar,
        const SizedBox(height: 18),
        TextField(
          controller: _qr,
          focusNode: _qrFocus,
          autofocus: true,
          readOnly: _isSubmitting,
          // Keep the web editing connection alive between scanner submissions.
          textInputAction: TextInputAction.unspecified,
          onEditingComplete: () {},
          onChanged: (_) => _refreshView(),
          onSubmitted: _submitCode,
          decoration: InputDecoration(
            labelText: tr('Kode QR'),
            hintText: tr('Pindai dengan pemindai USB atau masukkan kode'),
            suffixIcon: IconButton(
              onPressed: () => _submitCode(_qr.text),
              tooltip: tr('Tambah'),
              icon: const Icon(Icons.add),
            ),
          ),
        ),
        if (_feedback != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Semantics(
              liveRegion: true,
              child: Text(
                _feedback!,
                style: TextStyle(color: _scanOk ? colors.onSurfaceVariant : colors.error),
              ),
            ),
          ),
        const SizedBox(height: 24),
        Text('${tr('Antrean')} · ${_drafts.length}', style: Theme.of(context).textTheme.titleMedium),
        const Divider(height: 24),
        if (_drafts.isEmpty) Text(tr('Gunakan kamera PC, pemindai USB, atau ponsel yang dipasangkan.')),
        for (final d in _drafts) KeyedSubtree(key: ValueKey(d.item.id), child: _row(context, d, options)),
      ],
    );
    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('Ringkasan transaksi'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        Text('${_isBorrow ? tr('Peminjaman') : tr('Pengembalian')} · ${_drafts.length} ${tr('barang')}'),
        const Divider(height: 32),
        if (_isBorrow) ...[
          if (widget.borrowerOptions.isNotEmpty && widget.borrowerOptions.length <= 5) ...[
            Text(tr('Peminjam')),
            _choices(widget.borrowerOptions.toSet(), _borrower.text, (value) {
              _borrower.text = value;
              _refreshView();
            }),
            const SizedBox(height: 8),
          ],
          if (AppConfig.borrowers.trim().isEmpty ||
              widget.borrowerOptions.isEmpty ||
              widget.borrowerOptions.length > 5)
            TextField(
              controller: _borrower,
              onChanged: (_) => _refreshView(),
              decoration: InputDecoration(
                labelText: tr('Peminjam'),
                hintText: tr('Nama atau kode peminjam'),
                suffixIcon: widget.borrowerOptions.isEmpty
                    ? null
                    : PopupMenuButton<String>(
                        tooltip: tr('Pilih peminjam'),
                        icon: const Icon(Icons.expand_more),
                        onSelected: (name) {
                          _borrower.text = name;
                          _refreshView();
                        },
                        itemBuilder: (_) => [
                          for (final name in widget.borrowerOptions)
                            PopupMenuItem(value: name, child: Text(name)),
                        ],
                      ),
              ),
            ),
          const SizedBox(height: 18),
          Text(tr('Tujuan peminjaman')),
          _choices(options, _borrowDestinationLine, (code) {
            _borrowDestinationLine = code;
            _refreshView();
          }),
          const SizedBox(height: 16),
          Text(tr('Tanggal kembali')),
          Wrap(
            spacing: 6,
            children: [
              for (final days in [1, 7])
                ChoiceChip(
                  label: Text(days == 1 ? tr('Besok') : tr('7 hari lagi')),
                  selected: DateUtils.isSameDay(
                    _borrowExpectedReturnAt,
                    DateUtils.addDaysToDate(DateTime.now(), days),
                  ),
                  onSelected: (_) => _quickDate(days),
                ),
            ],
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.event_outlined),
            onPressed: _chooseDate,
            label: Text(
              _borrowExpectedReturnAt == null
                  ? tr('Pilih tanggal kembali.')
                  : DateFormat('dd MMM yyyy', dateLocale).format(_borrowExpectedReturnAt!),
            ),
          ),
        ] else
          Text(tr('Pilih rak untuk setiap barang di antrean.')),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(hint, style: TextStyle(color: colors.onSurfaceVariant)),
          ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _isSubmitting || hint != null ? null : _submit,
          child: _isSubmitting
              ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(_isBorrow ? tr('Konfirmasi pinjam') : tr('Konfirmasi kembali')),
        ),
      ],
    );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1360),
        child: LayoutBuilder(
          builder: (context, box) {
            const padding = EdgeInsets.all(24);
            if (box.maxWidth < 960 || MediaQuery.textScalerOf(context).scale(14) > 19) {
              return ListView(padding: padding, children: [queue, const Divider(height: 36), summary]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(padding: padding, child: queue),
                ),
                const VerticalDivider(width: 1),
                SizedBox(
                  width: 360,
                  child: ColoredBox(
                    color: colors.surface,
                    child: SingleChildScrollView(padding: padding, child: summary),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _row(BuildContext context, _QueuedItemDraft d, Set<String> choices) {
    final item = d.item;
    final invalid = _isBorrow != (item.status == ItemStatus.available);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name, style: Theme.of(context).textTheme.titleMedium),
                  Text(
                    [
                      item.qrCode,
                      item.currentLocation,
                      if (item.lastBorrowerName != null) item.lastBorrowerName!,
                      d.fromPairing ? tr('Pindai ponsel') : tr('Pindai PC'),
                    ].join(' · '),
                  ),
                ],
              ),
            ),
            Text(
              itemStatusLabel(item),
              style: TextStyle(
                color: invalid
                    ? Theme.of(context).colorScheme.error
                    : StatusColors.of(context).color(itemStatusTone(item)),
              ),
            ),
            IconButton(
              tooltip: tr('Hapus dari antrean'),
              onPressed: _removing.contains(d) ? null : () => _removeDraft(d),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        if (!_isBorrow && !invalid) ...[
          const SizedBox(height: 10),
          Text(tr('Rak tujuan')),
          _choices(choices, d.selectedLocation, (v) {
            d.selectedLocation = v;
            _refreshView();
          }),
        ],
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          title: Text(tr('Keterangan atau catatan (opsional)'), style: Theme.of(context).textTheme.bodySmall),
          children: [TextField(controller: d.descriptionController, maxLines: 2)],
        ),
        const Divider(height: 22),
      ],
    );
  }

  Widget _choices(Set<String> values, String? selected, ValueChanged<String> choose) {
    if (values.isEmpty) return Text(tr('Tidak ada lokasi aktif.'));
    return Wrap(
      spacing: 6,
      runSpacing: 2,
      children: [
        for (final value in values)
          ChoiceChip(label: Text(value), selected: selected == value, onSelected: (_) => choose(value)),
      ],
    );
  }
}
