import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../l10n/app_language.dart';
import '../../services/scan_queue.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, this.allowContinuous = false, this.onDetected, this.feedback});

  final bool allowContinuous;
  final String? Function()? feedback;
  final Future<bool> Function(String qrCode)? onDetected;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  bool _hasDetected = false;
  bool _success = false;
  final _scans = ScanQueue();
  String? _statusText;

  Future<void> _handleBarcode(BarcodeCapture capture) async {
    if (_hasDetected || !mounted) return;

    final barcode = capture.barcodes.isNotEmpty ? capture.barcodes.first : null;
    final rawValue = barcode?.rawValue?.trim();
    if (rawValue == null || rawValue.isEmpty) return;

    if (widget.allowContinuous && widget.onDetected != null) {
      if (!_scans.acceptFrame(rawValue)) return;
      final result = _scans.add(() async {
        if (!mounted) return false;
        return widget.onDetected!(rawValue);
      });
      setState(() {});
      try {
        final success = await result;
        if (!mounted) return;
        setState(() {
          _success = success;
          _statusText = widget.feedback?.call() ?? (success ? tr('Pindai berhasil') : tr('Pindai gagal'));
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _success = false;
          _statusText = tr('Pindai gagal');
        });
      }
      return;
    }

    _hasDetected = true;
    Navigator.of(context).pop(rawValue);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _scans.pending == 0,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          title: Text(tr('Pindai kode QR'), style: const TextStyle(color: Colors.white)),
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          actions: [
            if (_scans.pending > 0)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text('${tr('Antrean')} · ${_scans.pending}'),
              )
            else if (widget.allowContinuous)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () {
                  _hasDetected = true;
                  Navigator.pop(context);
                },
                child: Text(tr('Selesai')),
              ),
          ],
        ),
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            MobileScanner(
              onDetect: _handleBarcode,
              errorBuilder: (context, error, _) => Center(
                child: SizedBox(
                  width: 228,
                  child: Text(
                    tr('Kamera tidak tersedia. Periksa izin kamera, lalu buka kembali pemindai.'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ),
              ),
            ),
            Center(
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFE58F2A), width: 3),
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
            ),
            if (_statusText != null)
              Align(
                alignment: Alignment.topCenter,
                child: Container(
                  margin: const EdgeInsets.only(top: 24),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: _success ? const Color(0xFF146452) : const Color(0xFF942D2D),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _statusText!,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (!_success && _scans.pending == 0)
                        TextButton(
                          style: TextButton.styleFrom(foregroundColor: Colors.white),
                          onPressed: () => setState(() {
                            _statusText = null;
                            _scans.retryFrame();
                          }),
                          child: Text(tr('Pindai ulang')),
                        ),
                    ],
                  ),
                ),
              ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                margin: const EdgeInsets.all(20),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.68),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  widget.allowContinuous
                      ? tr(
                          'Arahkan kamera ke setiap kode QR. Pemindai akan tetap terbuka setelah setiap pindaian berhasil.',
                        )
                      : tr(
                          'Arahkan kamera ke kode QR. Aplikasi akan lanjut otomatis setelah pindaian berhasil.',
                        ),
                  style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.5),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
