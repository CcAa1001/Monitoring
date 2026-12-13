import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/app_language.dart';
import '../../data/inventory_repository.dart';
import '../../models/app_user.dart';
import '../../models/pairing_session.dart';
import '../../theme/status_colors.dart';
import '../mobile/mobile_ui.dart';
import '../scan/scan_screen.dart';

enum _PairActionMode {
  borrow,
  returnItem,
  registerItem,
}

class MobilePairScreen extends StatefulWidget {
  const MobilePairScreen({
    super.key,
    required this.repository,
    required this.currentUser,
  });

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
    if (code.isEmpty) return;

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
    }
  }

  Future<void> _connectByDesktopQr() async {
    final rawValue = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => const ScanScreen(),
      ),
    );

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
    _poller = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _refreshSession(),
    );
  }

  Future<void> _refreshSession() async {
    final code = _sessionController.text.trim();
    if (!_isConnected || code.isEmpty) return;

    try {
      final session = await widget.repository.getPairingSession(code);
      if (!mounted || session == null) return;
      setState(() {
        _session = session;
        _isConnected = session.connectedDeviceName != null && session.connectedDeviceName!.isNotEmpty;
        _selectedMode = _mapFromSessionMode(session.activeMode) ?? _selectedMode;
      });
    } catch (_) {
      // Keep the current view stable if the session refresh fails momentarily.
    }
  }

  Future<void> _scanForPc() async {
    final code = _sessionController.text.trim();
    if (!_isConnected || code.isEmpty) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ScanScreen(
          allowContinuous: true,
          onDetected: (qrCode) async {
            setState(() {
              _isBusy = true;
            });

            try {
              final session = await widget.repository.submitPhoneScan(
                sessionCode: code,
                qrCode: qrCode,
                mode: _selectedMode == _PairActionMode.returnItem
                    ? PairActionMode.returnItem
                    : _selectedMode == _PairActionMode.registerItem
                        ? PairActionMode.registerItem
                        : PairActionMode.borrow,
              );

              if (!mounted) return false;
              setState(() {
                _session = session;
                _statusText = _selectedMode == _PairActionMode.returnItem
                    ? tr('Barang kembali masuk antrean di desktop. Lanjutkan memindai atau beralih ke desktop untuk menyelesaikan pengembalian.')
                    : _selectedMode == _PairActionMode.registerItem
                        ? tr('QR barang baru dikirim ke desktop. Selesaikan registrasi barang di sana.')
                        : tr('Barang pinjam masuk antrean di desktop. Lanjutkan memindai atau beralih ke desktop untuk menyelesaikan peminjaman.');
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
                ? tr('Mode daftar barang dikirim ke desktop. Formulir barang baru akan terbuka di desktop setelah pindaian berikutnya.')
                : tr('Mode pinjam dikirim ke desktop. Antrean peminjaman akan segera terbuka di desktop.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusText = tr('Gagal mengirim mode yang dipilih ke sesi desktop.');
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
    if (!_isConnected || session == null) return;

    try {
      final cleared = await widget.repository.disconnectPairingSession(
        sessionCode: session.code,
      );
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
        return _PairActionMode.registerItem;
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
                          : tr('Pilih pinjam, kembali, atau daftar terlebih dahulu');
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
                                      Text(tr('Gunakan ponsel sebagai pemindai'), style: mText(context, 15, weight: FontWeight.w600)),
                                      const SizedBox(height: 6),
                                      Text(
                                        tr('Ponsel dapat memindai, tetapi tidak dapat meminjam atau mengembalikan sendiri. Sesi PC di ruang peralatan harus menyetujui aksinya.'),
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
                            leading: const IconTile(icon: Icons.qr_code_2_rounded, tone: MobileTone.pink, size: 30),
                            trailing: IconButton(
                              tooltip: tr('Pindai QR desktop'),
                              onPressed: _connectByDesktopQr,
                              icon: Icon(Icons.qr_code_scanner_rounded, color: p.primary),
                            ),
                            child: TextField(
                              controller: _sessionController,
                              enabled: !_isConnected,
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
                              tr('Alternatif: masukkan kode sambungan desktop secara manual jika kamera tidak dapat memindai QR.'),
                              style: mText(context, 12, color: p.muted, height: 1.5),
                            ),
                            const SizedBox(height: 14),
                            OutlinedButton.icon(
                              onPressed: _connectByDesktopQr,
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
                                      style: mText(context, 13, weight: FontWeight.w500, color: p.primary, height: 1.45),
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
                                    style: TextButton.styleFrom(foregroundColor: p.primary, textStyle: mText(context, 13, weight: FontWeight.w500)),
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
                              onPressed: _selectedMode != null ? _scanForPc : null,
                            )
                          : MobilePrimaryButton(
                              label: tr('Sambungkan ke sesi PC'),
                              trailingIcon: Icons.arrow_forward_rounded,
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
  const _PhoneSessionCard({
    required this.session,
  });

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
    Widget value(String text, {Color? color}) =>
        Text(text, style: mText(context, 14, weight: FontWeight.w500, color: color));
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
    required this.selectedMode,
    required this.isUpdating,
    required this.onSelected,
  });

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
                  boxShadow: <BoxShadow>[BoxShadow(color: p.cardShadow, blurRadius: 24, offset: const Offset(0, 4))],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    IconTile(icon: icon, tone: tone, size: 38),
                    const SizedBox(height: 10),
                    Text(
                      label,
                      style: mText(context, 13.5, weight: FontWeight.w600, color: selected ? p.primary : p.ink),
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
          tr('Pilih aksi sebelum memindai agar desktop dapat menempatkan QR ke alur pinjam, kembali, atau daftar yang tepat.'),
          style: mText(context, 12.5, color: p.muted, height: 1.5),
        ),
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            option(_PairActionMode.borrow, Icons.north_east_rounded, MobileTone.orange, tr('Pinjam')),
            const SizedBox(width: 10),
            option(_PairActionMode.returnItem, Icons.south_west_rounded, MobileTone.blue, tr('Kembali')),
            const SizedBox(width: 10),
            option(_PairActionMode.registerItem, Icons.add_box_rounded, MobileTone.lilac, tr('Daftar')),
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
