part of 'desktop_shell_screen_v2.dart';

class _QrOperations extends StatelessWidget {
  const _QrOperations({
    required this.available,
    required this.total,
    required this.onBorrow,
    required this.onReturn,
  });

  final int available;
  final int total;
  final VoidCallback? onBorrow;
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final readOnly = onBorrow == null && onReturn == null;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outline),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              readOnly ? tr('Ringkasan peralatan') : tr('Transaksi QR'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              readOnly
                  ? '${tr('Tersedia')}: $available / $total'
                  : tr('Pindai beberapa aset, lalu konfirmasi sekali di PC.'),
            ),
            if (!readOnly) ...[
              const SizedBox(height: 20),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  _QrButton(
                    label: tr('Peminjaman QR'),
                    icon: Icons.north_east_rounded,
                    shortcut: 'Alt B',
                    onTap: onBorrow,
                    primary: true,
                  ),
                  _QrButton(
                    label: tr('Pengembalian QR'),
                    icon: Icons.south_west_rounded,
                    shortcut: 'Alt R',
                    onTap: onReturn,
                    primary: false,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _QrButton extends StatelessWidget {
  const _QrButton({
    required this.label,
    required this.icon,
    required this.shortcut,
    required this.onTap,
    required this.primary,
  });
  final String label, shortcut;
  final IconData icon;
  final VoidCallback? onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final ink = primary ? Colors.white : Theme.of(context).colorScheme.onSurface;
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: primary ? null : Theme.of(context).colorScheme.surfaceContainerHighest,
        foregroundColor: ink,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 19),
          const SizedBox(width: 9),
          Flexible(
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: ink.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(shortcut, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class _ScannerSummary extends StatelessWidget {
  const _ScannerSummary({
    required this.session,
    required this.connected,
    required this.onPair,
    required this.onDisconnect,
  });
  final PairingSession? session;
  final bool connected;
  final VoidCallback onPair;
  final Future<void> Function() onDisconnect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = connected ? StatusColors.of(context).available : StatusColors.of(context).borrowed;
    final code = session?.code;
    final device = session?.connectedDeviceName?.trim();
    final scan = session?.lastScannedQr?.trim();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(tr('Pemindai ponsel'), style: theme.textTheme.titleMedium),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 8, color: color),
                    const SizedBox(width: 6),
                    Text(
                      connected ? tr('Terhubung') : tr('Menunggu'),
                      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (code != null)
              Row(
                children: [
                  Expanded(child: Text(tr('Kode sambungan'), style: theme.textTheme.bodySmall)),
                  Flexible(
                    child: SelectableText(
                      code,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: tr('Salin kode'),
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: code));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(tr('Kode disalin'))));
                      }
                    },
                  ),
                ],
              )
            else
              Text(
                tr('Sambungkan ponsel untuk memindai barang dari rak.'),
                style: theme.textTheme.bodyMedium,
              ),
            if (connected) ...[
              Row(
                children: [
                  const Icon(Icons.smartphone_rounded, size: 17),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      device == null || device.isEmpty ? tr('Ponsel tersambung') : device,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                "${tr('Pindaian terakhir')}  ·  ${scan == null || scan.isEmpty ? '—' : scan}",
                style: theme.textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const Divider(height: 18),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: onPair,
                  icon: const Icon(Icons.qr_code_rounded, size: 19),
                  label: Text(code == null ? tr('Sambungkan ponsel') : tr('Lihat QR')),
                ),
                if (connected) TextButton(onPressed: onDisconnect, child: Text(tr('Putuskan'))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
