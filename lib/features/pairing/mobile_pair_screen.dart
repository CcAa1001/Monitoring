import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/app_language.dart';
import '../../data/inventory_repository.dart';
import '../../models/app_user.dart';
import '../../models/pairing_session.dart';
import '../../theme/status_colors.dart';
import '../mobile/mobile_ui.dart';
import '../scan/scan_screen.dart';

enum _PairActionMode { borrow, returnItem, registerItem }

class MobilePairScreen extends StatefulWidget {
  const MobilePairScreen({super.key, required this.repository, required this.currentUser});

  final InventoryRepository repository;
  final AppUser currentUser;

  @override
  State<MobilePairScreen> createState() => _MobilePairScreenState();
}

class _MobilePairScreenState extends State<MobilePairScreen> {
  final TextEditingController _sessionController = TextEditingController();
  bool _isConnected = false;
  bool _isBusy = false;
  bool _isSettingMode = false;
  bool _polling = false;
  int _revision = 0;
  String? _statusText;
  PairingSession? _session;
  Timer? _poller;
  _PairActionMode? _selectedMode;

  String? _extractPairCode(String rawValue) {
    final uri = Uri.tryParse(rawValue);
    final code = uri?.queryParameters['code'];
    if (uri?.scheme == 'factory-monitoring' && uri?.host == 'pair' && code != null && code.isNotEmpty) {
      return code;
    }

    return null;
  }

  @override
  void dispose() {
    _poller?.cancel();
    _sessionController.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final code = _sessionController.text.trim();
    if (code.isEmpty || _isConnected || _isBusy) return;
    _revision++;
    setState(() => _isBusy = true);
    try {
      final session = await widget.repository.connectPhoneToSession(
        sessionCode: code,
        deviceName: widget.currentUser.name,
      );

      if (!mounted) return;
      setState(() {
        _isConnected = true;
        _session = session;
        _selectedMode = _mapFromSessionMode(session.activeMode);
        _statusText = tr('Tersambung ke sesi PC ruang peralatan.');
      });
      _startPolling();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusText = tr('Kode sesi tidak ditemukan.');
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _connectByDesktopQr() async {
    final rawValue = await Navigator.of(context)
        .push<String>(MaterialPageRoute<String>(builder: (_) => const ScanScreen()));

    if (rawValue == null || !mounted) return;
    final code = _extractPairCode(rawValue);
    if (code == null) {
      setState(() {
        _statusText = tr('QR tersebut bukan QR sambungan desktop.');
      });
      return;
    }

    _sessionController.text = code;
    await _connect();
  }

  void _startPolling() {
    _poller?.cancel();
    _poller = Timer.periodic(const Duration(seconds: 2), (_) => _refreshSession());
  }

  Future<void> _refreshSession() async {
    final code = _sessionController.text.trim();
    if (!_isConnected || code.isEmpty || _isBusy || _isSettingMode || _polling) return;
    _polling = true;
    final revision = _revision;
    try {
      final session = await widget.repository.getPairingSession(code);
      if (!mounted || revision != _revision || !_isConnected) return;
      setState(() {
        _session = session;
        _isConnected = session?.connectedDeviceName == widget.currentUser.name;
        if (!_isConnected) {
          _poller?.cancel();
          _selectedMode = null;
          _statusText = tr('Ponsel terputus dari sesi desktop.');
        } else {
          _selectedMode = _mapFromSessionMode(session!.activeMode);
          if (_statusText == tr('Periksa sambungan ponsel.')) {
            _statusText = tr('Tersambung ke sesi PC ruang peralatan.');
          }
        }
      });
    } catch (_) {
      if (mounted && revision == _revision) setState(() => _statusText = tr('Periksa sambungan ponsel.'));
    } finally {
      _polling = false;
    }
  }

  Future<void> _scanForPc() async {
    final code = _sessionController.text.trim();
    if (!_isConnected || code.isEmpty || _isBusy || _isSettingMode) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ScanScreen(
          allowContinuous: true,
          feedback: () => _statusText,
          onDetected: (qrCode) async {
            if (!mounted || !_isConnected || _selectedMode == null) return false;
            _revision++;
            setState(() {
              _isBusy = true;
            });

            try {
              final item = _selectedMode == _PairActionMode.registerItem
                  ? null
                  : await widget.repository.findItemByQr(qrCode);
              if (!mounted) return false;
              if (item == null && _selectedMode != _PairActionMode.registerItem) {
                setState(() => _statusText = tr('Kode QR tidak ditemukan di sistem.'));
                return false;
              }
              if (_session?.pendingScans.any((entry) => entry.qrCode == (item?.qrCode ?? qrCode)) == true) {
                setState(() => _statusText = tr('{qr} sudah ada di antrean ini.', {'qr': qrCode}));
                return false;
              }
              final session = await widget.repository.submitPhoneScan(
                sessionCode: code,
                qrCode: item?.qrCode ?? qrCode,
                mode: _selectedMode == _PairActionMode.returnItem
                    ? PairActionMode.returnItem
                    : _selectedMode == _PairActionMode.registerItem
                    ? PairActionMode.registerItem
                    : PairActionMode.borrow,
              );

              if (!mounted) return false;
              setState(() {
                _session = session;
                _statusText = '${item?.name ?? qrCode} · ${tr('Antrean')}: ${session.pendingScans.length}';
              });
              return true;
            } catch (_) {
              if (!mounted) return false;
              setState(() {
                _statusText = tr('Gagal mengirim pindaian ke sesi desktop.');
              });
              return false;
            } finally {
              if (mounted) {
                setState(() {
                  _isBusy = false;
                });
              }
            }
          },
        ),
      ),
    );
  }

  Future<void> _selectMode(_PairActionMode mode) async {
    if (!_isConnected || _session == null) {
      setState(() {
        _selectedMode = mode;
      });
      return;
    }

    _revision++;
    setState(() {
      _isSettingMode = true;
      _selectedMode = mode;
    });

    try {
      final updatedSession = await widget.repository.setPairingMode(
        sessionCode: _session!.code,
        mode: mode == _PairActionMode.borrow
            ? PairActionMode.borrow
            : mode == _PairActionMode.returnItem
            ? PairActionMode.returnItem
            : PairActionMode.registerItem,
      );

      if (!mounted) return;
      setState(() {
        _session = updatedSession;
        _statusText = mode == _PairActionMode.returnItem
            ? tr('Mode kembali dikirim ke desktop. Antrean pengembalian akan segera terbuka di desktop.')
            : mode == _PairActionMode.registerItem
            ? tr(
                'Mode daftar barang dikirim ke desktop. Formulir barang baru akan terbuka di desktop setelah pindaian berikutnya.',
              )
            : tr('Mode pinjam dikirim ke desktop. Antrean peminjaman akan segera terbuka di desktop.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _selectedMode = _mapFromSessionMode(_session?.activeMode);
        _statusText = tr('Periksa sambungan dan selesaikan antrean sebelumnya di PC.');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSettingMode = false;
        });
      }
    }
  }

  Future<void> _disconnect() async {
    final session = _session;
    if (!_isConnected || session == null || _isBusy || _isSettingMode) return;
    if (session.pendingScans.isNotEmpty) {
      setState(() => _statusText = tr('Selesaikan antrean di PC sebelum memutuskan sambungan.'));
      return;
    }
    _revision++;
    try {
      final cleared = await widget.repository.disconnectPairingSession(sessionCode: session.code);
      if (!mounted) return;
      setState(() {
        _session = cleared;
        _isConnected = false;
        _selectedMode = null;
        _statusText = tr('Ponsel terputus dari sesi desktop.');
      });
      _poller?.cancel();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusText = tr('Gagal memutuskan sambungan dari sesi desktop.');
      });
    }
  }

  _PairActionMode? _mapFromSessionMode(PairActionMode? mode) {
    switch (mode) {
      case PairActionMode.borrow:
        return _PairActionMode.borrow;
      case PairActionMode.returnItem:
        return _PairActionMode.returnItem;
      case PairActionMode.registerItem:
        return widget.currentUser.role == UserRole.admin ? _PairActionMode.registerItem : null;
      case null:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: mobileTheme(context),
      child: Builder(
        builder: (context) {
          final p = MobilePalette.of(context);
          final scanLabel = _isBusy
              ? tr('Mengirim pindaian...')
              : _selectedMode == _PairActionMode.returnItem
              ? tr('Pindai barang untuk dikembalikan')
              : _selectedMode == _PairActionMode.borrow
              ? tr('Pindai barang untuk dipinjam')
              : _selectedMode == _PairActionMode.registerItem
              ? tr('Pindai QR untuk barang baru')
              : tr('Pilih aksi');
          return Scaffold(
            backgroundColor: p.page,
            body: MobileBackdrop(
              child: SafeArea(
                child: Column(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: MobileTopBar(
                        title: tr('Sambungkan pemindai'),
                        onBack: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
                        children: <Widget>[
                          SoftCard(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                const IconTile(icon: Icons.phonelink_setup_rounded, tone: MobileTone.lilac),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        tr('Gunakan ponsel sebagai pemindai'),
                                        style: mText(context, 15, weight: FontWeight.w600),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        tr(
                                          'Ponsel dapat memindai, tetapi tidak dapat meminjam atau mengembalikan sendiri. Sesi PC di ruang peralatan harus menyetujui aksinya.',
                                        ),
                                        style: mText(context, 12.5, color: p.muted, height: 1.5),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        tr('Masuk sebagai {name}', {'name': widget.currentUser.name}),
                                        style: mText(context, 12, weight: FontWeight.w500, color: p.primary),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          FieldCard(
                            label: tr('Kode sambungan'),
                            leading: const IconTile(
                              icon: Icons.qr_code_2_rounded,
                              tone: MobileTone.pink,
                              size: 30,
                            ),
                            trailing: IconButton(
                              tooltip: tr('Pindai QR desktop'),
                              onPressed: _isBusy || _isConnected ? null : _connectByDesktopQr,
                              icon: Icon(Icons.qr_code_scanner_rounded, color: p.primary),
                            ),
                            child: TextField(
                              controller: _sessionController,
                              enabled: !_isConnected && !_isBusy,
                              textCapitalization: TextCapitalization.characters,
                              onSubmitted: (_) => _connect(),
                              style: mText(context, 15, weight: FontWeight.w500),
                              decoration: InputDecoration(
                                isDense: true,
                                filled: false,
                                contentPadding: EdgeInsets.zero,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                disabledBorder: InputBorder.none,
                                hintText: tr('Masukkan kode sambungan dari PC'),
                              ),
                            ),
                          ),
                          if (!_isConnected) ...<Widget>[
                            const SizedBox(height: 10),
                            Text(
                              tr(
                                'Alternatif: masukkan kode sambungan desktop secara manual jika kamera tidak dapat memindai QR.',
                              ),
                              style: mText(context, 12, color: p.muted, height: 1.5),
                            ),
                            const SizedBox(height: 14),
                            OutlinedButton.icon(
                              onPressed: _isBusy || _isConnected ? null : _connectByDesktopQr,
                              icon: const Icon(Icons.qr_code_scanner_rounded),
                              label: Text(tr('Pindai QR desktop')),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: p.primary,
                                backgroundColor: p.primarySoft,
                                side: BorderSide.none,
                                minimumSize: const Size.fromHeight(52),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                textStyle: mText(context, 15, weight: FontWeight.w600),
                              ),
                            ),
                          ],
                          if (_statusText != null) ...<Widget>[
                            const SizedBox(height: 16),
                            SoftCard(
                              color: p.primarySoft,
                              child: Row(
                                children: <Widget>[
                                  Icon(Icons.info_rounded, color: p.primary, size: 20),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _statusText!,
                                      style: mText(
                                        context,
                                        13,
                                        weight: FontWeight.w500,
                                        color: p.primary,
                                        height: 1.45,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (_session != null) ...<Widget>[
                            const SizedBox(height: 22),
                            SectionTitle(title: tr('Sambungan saat ini')),
                            const SizedBox(height: 12),
                            _PhoneSessionCard(session: _session!),
                          ],
                          if (_isConnected) ...<Widget>[
                            const SizedBox(height: 22),
                            _ModePicker(
                              canRegister: widget.currentUser.role == UserRole.admin,
                              selectedMode: _selectedMode,
                              isUpdating: _isSettingMode,
                              onSelected: _selectMode,
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: TextButton.icon(
                                    onPressed: _refreshSession,
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: Text(tr('Perbarui status sambungan'), textAlign: TextAlign.center),
                                    style: TextButton.styleFrom(
                                      foregroundColor: p.primary,
                                      textStyle: mText(context, 13, weight: FontWeight.w500),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: TextButton.icon(
                                    onPressed: _disconnect,
                                    icon: const Icon(Icons.link_off_rounded),
                                    label: Text(tr('Putuskan ponsel'), textAlign: TextAlign.center),
                                    style: TextButton.styleFrom(
                                      foregroundColor: StatusColors.of(context).overdue,
                                      textStyle: mText(context, 13, weight: FontWeight.w500),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
                      child: _isConnected
                          ? MobilePrimaryButton(
                              label: scanLabel,
                              icon: Icons.qr_code_scanner_rounded,
                              busy: _isBusy,
                              onPressed: _selectedMode != null && !_isSettingMode ? _scanForPc : null,
                            )
                          : MobilePrimaryButton(
                              label: tr('Sambungkan ke sesi PC'),
                              trailingIcon: Icons.arrow_forward_rounded,
                              busy: _isBusy,
                              onPressed: _connect,
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PhoneSessionCard extends StatelessWidget {
  const _PhoneSessionCard({required this.session});

  final PairingSession session;

  String get _statusLabel {
    switch (session.status) {
      case PairingSessionStatus.waitingForPhone:
        return tr('Menunggu persetujuan desktop');
      case PairingSessionStatus.connected:
        return tr('Siap memindai');
      case PairingSessionStatus.scanned:
        return tr('Pindaian terkirim ke desktop');
      case PairingSessionStatus.idle:
        return tr('Siaga');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    Widget value(String text, {Color? color}) => Text(
      text,
      style: mText(context, 14, weight: FontWeight.w500, color: color),
    );
    return Column(
      children: <Widget>[
        FieldCard(
          label: 'Status',
          leading: const IconTile(icon: Icons.wifi_tethering_rounded, tone: MobileTone.blue, size: 30),
          child: value(_statusLabel, color: p.primary),
        ),
        const SizedBox(height: 12),
        FieldCard(
          label: tr('Kode sambungan'),
          leading: const IconTile(icon: Icons.tag_rounded, tone: MobileTone.lilac, size: 30),
          child: value(session.code),
        ),
        const SizedBox(height: 12),
        FieldCard(
          label: tr('Perangkat tersambung'),
          leading: const IconTile(icon: Icons.smartphone_rounded, tone: MobileTone.pink, size: 30),
          child: value(session.connectedDeviceName ?? tr('Desktop belum melaporkan perangkat.')),
        ),
        const SizedBox(height: 12),
        FieldCard(
          label: tr('Pindaian terakhir'),
          leading: const IconTile(icon: Icons.qr_code_rounded, tone: MobileTone.orange, size: 30),
          child: value(
            session.lastScannedQr == null || session.lastScannedQr!.isEmpty
                ? tr('Belum ada QR yang dikirim dari ponsel ini.')
                : session.lastScannedQr!,
          ),
        ),
      ],
    );
  }
}

class _ModePicker extends StatelessWidget {
  const _ModePicker({
    required this.canRegister,
    required this.selectedMode,
    required this.isUpdating,
    required this.onSelected,
  });

  final bool canRegister;
  final _PairActionMode? selectedMode;
  final bool isUpdating;
  final ValueChanged<_PairActionMode> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = MobilePalette.of(context);
    Widget option(_PairActionMode mode, IconData icon, MobileTone tone, String label) {
      final selected = selectedMode == mode;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: Material(
            color: selected ? p.primarySoft : p.card,
            borderRadius: BorderRadius.circular(15),
            child: InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: isUpdating ? null : () => onSelected(mode),
              child: Container(
                constraints: const BoxConstraints(minHeight: 96),
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: selected ? p.primary : Colors.transparent, width: 2),
                  boxShadow: <BoxShadow>[
                    BoxShadow(color: p.cardShadow, blurRadius: 24, offset: const Offset(0, 4)),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    IconTile(icon: icon, tone: tone, size: 38),
                    const SizedBox(height: 10),
                    Text(
                      label,
                      style: mText(
                        context,
                        13.5,
                        weight: FontWeight.w600,
                        color: selected ? p.primary : p.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SectionTitle(title: tr('Pilih aksi')),
        const SizedBox(height: 6),
        Text(
          tr('Pindai beberapa aset, lalu konfirmasi sekali di PC.'),
          style: mText(context, 12.5, color: p.muted, height: 1.5),
        ),
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            option(_PairActionMode.borrow, Icons.north_east_rounded, MobileTone.orange, tr('Pinjam')),
            const SizedBox(width: 10),
            option(_PairActionMode.returnItem, Icons.south_west_rounded, MobileTone.blue, tr('Kembali')),
            if (canRegister) ...[
              const SizedBox(width: 10),
              option(_PairActionMode.registerItem, Icons.add_box_rounded, MobileTone.lilac, tr('Daftar')),
            ],
          ],
        ),
        if (isUpdating) ...<Widget>[
          const SizedBox(height: 12),
          LinearProgressIndicator(color: p.primary, backgroundColor: p.primarySoft),
        ],
      ],
    );
  }
}
