import 'package:flutter/material.dart';

/// Check once before showing login. Rechecking must never recreate the client.
class TrialGate extends StatefulWidget {
  const TrialGate({super.key, required this.check, required this.child});
  final Future<bool> Function() check;
  final Widget child;

  @override
  State<TrialGate> createState() => _TrialGateState();
}

class _TrialGateState extends State<TrialGate> {
  late Future<bool> _ready = widget.check();

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _ready,
    builder: (context, snapshot) {
      if (snapshot.data == true) return widget.child;
      final checking = snapshot.connectionState != ConnectionState.done;
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: const Color(0xFFF7F7F5),
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: 384,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Monitoring  /  Uji perpustakaan', style: TextStyle(color: Color(0xFF315DC1))),
                    const SizedBox(height: 16),
                    if (checking) ...[
                      const Text('Memeriksa server uji…'),
                      const SizedBox(height: 16),
                      const LinearProgressIndicator(),
                    ] else ...[
                      const Text(
                        'Sesi belum bisa dimulai',
                        style: TextStyle(fontSize: 23, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        snapshot.hasError
                            ? 'Periksa koneksi internet. Jika masalah berlanjut, minta admin memeriksa akses dan aktivasi server uji.'
                            : 'Minta admin memeriksa 20 buku uji, akun petugas, fungsi transaksi, dan Realtime.',
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: () => setState(() {
                          _ready = widget.check();
                        }),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Periksa lagi'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
