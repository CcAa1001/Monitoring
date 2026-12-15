import '../../config/app_config.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_language.dart';
import '../../data/inventory_repository.dart';
import '../../models/allowed_location.dart';
import '../../models/app_user.dart';
import '../../models/item.dart';
import '../../models/handover.dart';
import '../../models/pairing_session.dart';
import '../../theme/status_colors.dart';
import '../../services/scan_queue.dart';
import '../scan/scan_screen.dart';
import '../root/workstation.dart';
import 'action_flow_screen.dart';

part 'transaction_queue_screen_widgets.dart';

class TransactionQueueScreen extends StatefulWidget {
  const TransactionQueueScreen({
    super.key,
    required this.repository,
    required this.mode,
    required this.currentUser,
    this.pairingSession,
    this.borrowerOptions = const [],
  });

  final InventoryRepository repository;
  final WorkflowMode mode;
  final AppUser currentUser;
  final PairingSession? pairingSession;
  final List<String> borrowerOptions;

  @override
  State<TransactionQueueScreen> createState() => _TransactionQueueScreenState();
}

class _TransactionQueueScreenState extends State<TransactionQueueScreen> {
  late Future<List<AllowedLocation>> _locationsFuture;
  final List<_QueuedItemDraft> _drafts = <_QueuedItemDraft>[];
  PairingSession? _livePairingSession;
  Timer? _pairingPoller;
  bool _isRefreshingPair = false;
  bool _isSubmitting = false;
  final _removing = <_QueuedItemDraft>{};
  String? _borrowDestinationLine;
  DateTime? _borrowExpectedReturnAt;

  final _borrower = TextEditingController();
  final _qr = TextEditingController();
  final _qrFocus = FocusNode();
  late bool _isBorrow;
  final _scans = ScanQueue();
  bool get _reading => _scans.pending > 0;
  bool _offline = false;
  String? _feedback;
  bool _scanOk = false;
  bool get _paired => _livePairingSession?.connectedDeviceName?.isNotEmpty == true;
  bool get _modeConflict => _livePairingSession?.pendingScans.any((e) => e.mode != _pairMode) ?? false;
  PairActionMode get _pairMode => _isBorrow ? PairActionMode.borrow : PairActionMode.returnItem;

  @override
  void initState() {
    super.initState();
    _isBorrow = widget.mode == WorkflowMode.borrow;
    // USB scanners send hardware Enter. Handle it before the web text input
    // action closes the connection, so the next book can follow immediately.
    _qrFocus.onKeyEvent = (_, event) {
      if (event.logicalKey != LogicalKeyboardKey.enter &&
          event.logicalKey != LogicalKeyboardKey.numpadEnter) {
        return KeyEventResult.ignored;
      }
      if (event is KeyDownEvent && _qr.value.composing.isCollapsed) {
        _submitCode(_qr.text);
      }
      return KeyEventResult.handled;
    };
    _livePairingSession = widget.pairingSession;
    _locationsFuture = _loadLocations();
    _startPairingPolling();
  }

  @override
  void dispose() {
    _pairingPoller?.cancel();
    _qr.dispose();
    _qrFocus.dispose();
    _borrower.dispose();
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  Future<List<AllowedLocation>> _loadLocations() async {
    final locations = await widget.repository.getAllowedLocations();
    return locations.where((l) => l.isActive).toList();
  }

  void _startPairingPolling() {
    final code = widget.pairingSession?.code;
    if (code == null || code.isEmpty) return;

    _refreshPairingSession(showLoader: false);
    _pairingPoller = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _refreshPairingSession(showLoader: false),
    );
  }

  Future<void> _refreshPairingSession({bool showLoader = true}) async {
    final code = widget.pairingSession?.code;
    if (code == null || code.isEmpty || _isRefreshingPair || _isSubmitting) return;

    if (showLoader && mounted) {
      setState(() {
        _isRefreshingPair = true;
      });
    } else {
      _isRefreshingPair = true;
    }

    try {
      final session = await widget.repository.getPairingSession(code);
      if (!mounted || _isSubmitting) return;
      if (session == null) {
        setState(() {
          _offline = true;
          _livePairingSession = null;
        });
        return;
      }
      _offline = false;
      _livePairingSession = session;
      await _ingestPendingScans(session);
      if (mounted) {
        setState(() {});
      }
    } catch (_) {
      if (mounted) setState(() => _offline = true);
    } finally {
      _isRefreshingPair = false;
      if (showLoader && mounted) {
        setState(() {});
      }
    }
  }

  Future<void> _ingestPendingScans(PairingSession session) async {
    final matchingEntries = session.pendingScans.where((entry) => entry.mode == _pairMode).toList();
    for (final entry in matchingEntries) {
      final existing = _drafts.where((d) => d.item.qrCode == entry.qrCode);
      if (existing.isNotEmpty) {
        existing.first.fromPairing = true;
        continue;
      }
      final item = await widget.repository.findItemByQr(entry.qrCode);
      if (!mounted || _isSubmitting || entry.mode != _pairMode) return;
      if (item == null) {
        await widget.repository.consumePairingScan(sessionCode: session.code, qrCode: entry.qrCode);
        if (!mounted) return;
        _report(tr('Kode QR tidak ditemukan di sistem.'), false);
        continue;
      }
      _addDraft(item, fromPairing: true);
    }
  }

  void _report(String text, bool ok) {
    setState(() {
      _feedback = text;
      _scanOk = ok;
    });
  }

  bool _addDraft(Item item, {required bool fromPairing}) {
    final existing = _drafts.where((d) => d.item.id == item.id);
    if (existing.isNotEmpty) {
      if (fromPairing) existing.first.fromPairing = true;
      _report(tr('{qr} sudah ada di antrean ini.', {'qr': item.qrCode}), false);
      return false;
    }
    _drafts.add(_QueuedItemDraft(item: item, fromPairing: fromPairing));
    _report('${item.name} · ${item.qrCode} · ${tr('Antrean')}: ${_drafts.length}', true);
    return true;
  }

  Future<bool> _read(String raw) async {
    final code = raw.trim();
    if (code.isEmpty || _isSubmitting || !mounted) return false;
    final result = _scans.add(() => _lookup(code));
    setState(() {});
    try {
      return await result;
    } finally {
      if (mounted) setState(() {});
    }
  }

  Future<bool> _lookup(String code) async {
    if (!mounted) return false;
    try {
      final item = await widget.repository.findItemByQr(code);
      if (!mounted) return false;
      if (item == null) {
        _report(tr('Kode QR tidak ditemukan di sistem.'), false);
        return false;
      }
      return _addDraft(item, fromPairing: false);
    } catch (_) {
      if (mounted) _report(tr('Tidak dapat terhubung. Coba lagi.'), false);
      return false;
    }
  }

  Future<void> _scanItemFromDesktop() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ScanScreen(allowContinuous: true, onDetected: _read, feedback: () => _feedback),
      ),
    );
    if (mounted) _qrFocus.requestFocus();
  }

  Future<void> _removeDraft(_QueuedItemDraft draft) async {
    if (_isSubmitting || !_drafts.contains(draft) || !_removing.add(draft)) return;
    setState(() {});
    final index = _drafts.indexOf(draft);
    try {
      if (draft.fromPairing && _paired) {
        await widget.repository.consumePairingScan(
          sessionCode: _livePairingSession!.code,
          qrCode: draft.item.qrCode,
        );
        await _refreshPairingSession(showLoader: false);
      }
    } catch (_) {
      if (mounted) _showRetry();
      return;
    } finally {
      _removing.remove(draft);
      if (mounted) setState(() {});
    }
    if (!mounted) return;
    setState(() {
      _drafts.remove(draft);
    });

    _qrFocus.requestFocus();
    _report(tr('{name} dihapus dari antrean.', {'name': draft.item.name}), true);
    final originalMode = _pairMode;
    var restored = false;
    // The undo action is only valid on this desk. A snackbar with an action
    // may remain open indefinitely when accessibility navigation is enabled.
    final messenger = ScaffoldMessenger.of(context);
    messenger.removeCurrentSnackBar();
    await messenger
        .showSnackBar(
          SnackBar(
            content: Text(tr('{name} dihapus dari antrean.', {'name': draft.item.name})),
            action: SnackBarAction(
              label: tr('Urungkan'),
              onPressed: () {
                if (!mounted ||
                    _pairMode != originalMode ||
                    _isSubmitting ||
                    _drafts.any((d) => d.item.id == draft.item.id)) {
                  return;
                }
                restored = true;
                final safeIndex = index < 0 ? _drafts.length : index.clamp(0, _drafts.length).toInt();
                setState(() {
                  draft.fromPairing = false;
                  _drafts.insert(safeIndex, draft);
                  _feedback = null;
                });
              },
            ),
          ),
        )
        .closed;

    if (!restored) {
      draft.dispose();
    }
  }

  void _refreshView() => setState(() {});

  void _changeMode(bool borrow) {
    if (_drafts.isNotEmpty || _reading) return;
    setState(() {
      _isBorrow = borrow;
      _feedback = null;
      _borrower.clear();
      _borrowDestinationLine = null;
      _borrowExpectedReturnAt = null;
    });
    _qrFocus.requestFocus();
    _refreshPairingSession(showLoader: false);
  }

  Future<void> _submitCode(String code) async {
    if (_isSubmitting) return;
    _qr.clear();
    _qrFocus.requestFocus();
    await _read(code);
  }

  void _quickDate(int days) {
    final now = DateTime.now();
    setState(() => _borrowExpectedReturnAt = endOfLoanDay(DateTime(now.year, now.month, now.day + days)));
  }

  Future<void> _chooseDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: DateTime(today.year + 2, today.month, today.day),
      initialDate: _borrowExpectedReturnAt?.isAfter(today) == true
          ? _borrowExpectedReturnAt
          : today.add(const Duration(days: 1)),
    );
    if (selected != null && mounted) setState(() => _borrowExpectedReturnAt = endOfLoanDay(selected));
  }

  void _showRetry() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(tr('Tidak dapat terhubung. Coba lagi.'))));
  }

  Future<void> _submit() async {
    if (_isSubmitting || _removing.isNotEmpty || widget.currentUser.role == UserRole.viewer) return;
    if (_blockedReason != null || !workstation(context)) return;
    setState(() => _isSubmitting = true);
    final processedCount = _drafts.length;
    try {
      await widget.repository.confirmHandover(
        Handover(
          borrow: _isBorrow,
          operatorName: widget.currentUser.name,
          borrower: _borrower.text,
          due: _borrowExpectedReturnAt,
          station: _paired ? _livePairingSession!.code : null,
          lines: [
            for (final d in _drafts)
              HandoverLine(
                d.item,
                _isBorrow ? _borrowDestinationLine! : d.selectedLocation!,
                note: d.descriptionController.text.trim().isEmpty
                    ? null
                    : d.descriptionController.text.trim(),
                phone: d.fromPairing,
              ),
          ],
        ),
      );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.removeCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _isBorrow
                ? tr('Transaksi peminjaman disimpan untuk {count} barang.', {'count': processedCount})
                : tr('Transaksi pengembalian disimpan untuk {count} barang.', {'count': processedCount}),
          ),
        ),
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      _report(
        tr('Penyimpanan belum terverifikasi. Periksa riwayat dan muat ulang sebelum mencoba lagi.'),
        false,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  String? get _blockedReason {
    if (_reading || _removing.isNotEmpty) return tr('Memproses pindaian…');
    if (_qr.text.trim().isNotEmpty) return tr('Tambahkan atau hapus kode yang belum diproses.');
    if (_modeConflict) return tr('Selesaikan antrean sesuai mode ponsel.');
    if (_drafts.any((d) => d.fromPairing) && (!_paired || _offline)) return tr('Periksa sambungan ponsel.');
    if (_drafts.isEmpty) return tr('Pindai minimal 1 aset untuk melanjutkan.');
    if (_isBorrow) {
      final alreadyOut = _drafts.where((draft) => draft.item.status != ItemStatus.available).length;
      if (alreadyOut > 0) {
        return tr('{count} aset sedang dipinjam. Hapus dari antrean untuk melanjutkan.', {
          'count': alreadyOut,
        });
      }
      if (_borrower.text.trim().isEmpty) return tr('Pilih atau masukkan peminjam.');
      if (_borrowDestinationLine == null) return tr('Pilih tujuan peminjaman.');
      if (_borrowExpectedReturnAt?.isAfter(DateTime.now()) != true) return tr('Pilih tanggal kembali.');
      return null;
    }
    final alreadyIn = _drafts.where((draft) => draft.item.status != ItemStatus.borrowed).length;
    if (alreadyIn > 0) {
      return tr('{count} aset sudah tersedia di rak. Hapus dari antrean untuk melanjutkan.', {
        'count': alreadyIn,
      });
    }
    final missingRack = _drafts.where((draft) => draft.selectedLocation == null).length;
    if (missingRack > 0) return tr('Pilih rak tujuan untuk {count} aset lagi.', {'count': missingRack});
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (!workstation(context) || widget.currentUser.role == UserRole.viewer) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(tr('Konfirmasi hanya di PC stasiun kerja.'))),
      );
    }
    return PopScope(
      canPop: !_isSubmitting && !_reading && _removing.isEmpty && _drafts.isEmpty,
      onPopInvokedWithResult: (popped, _) async {
        if (popped) {
          if (!_isSubmitting) ScaffoldMessenger.of(context).removeCurrentSnackBar();
          return;
        }
        if (_isSubmitting || _reading || _removing.isNotEmpty || _drafts.isEmpty) return;
        final leave = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(tr('Tutup transaksi ini?')),
            content: Text(tr('Pilihan dan pindaian PC akan hilang. Pindaian ponsel tetap di antrean.')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(tr('Lanjutkan'))),
              FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(tr('Tutup transaksi'))),
            ],
          ),
        );
        if (leave == true && context.mounted && !_isSubmitting && !_reading) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: tr('Tutup transaksi'),
            onPressed: _isSubmitting ? null : () => Navigator.maybePop(context),
            icon: const Icon(Icons.close_rounded),
          ),
          title: Text(tr('Transaksi QR')),
          actions: [
            if (_paired || _offline)
              TextButton.icon(
                onPressed: _isSubmitting ? null : () => _refreshPairingSession(),
                icon: Icon(_offline ? Icons.sync_problem : Icons.smartphone),
                label: Text(_offline ? tr('Muat ulang') : tr('Ponsel tersambung')),
              ),
            const SizedBox(width: 20),
          ],
        ),
        body: AbsorbPointer(
          absorbing: _isSubmitting,
          child: FutureBuilder<List<AllowedLocation>>(
            future: _locationsFuture,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: FilledButton.icon(
                    onPressed: () => setState(() => _locationsFuture = _loadLocations()),
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(tr('Muat ulang')),
                  ),
                );
              }
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              return _desk(context, snapshot.data!);
            },
          ),
        ),
      ),
    );
  }
}
