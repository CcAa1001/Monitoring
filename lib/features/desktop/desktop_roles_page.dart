part of 'desktop_shell_screen_v2.dart';

class _RoleDefinition {
  const _RoleDefinition({
    required this.name,
    required this.permissions,
  });

  final String name;
  final List<String> permissions;
}

class _DesktopRolesPage extends StatelessWidget {
  const _DesktopRolesPage({
    required this.roles,
    required this.onManageUsers,
  });

  final List<_RoleDefinition> roles;
  final VoidCallback onManageUsers;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListView(
      children: <Widget>[
        DesktopSectionHeader(
          title: tr('Peran'),
          subtitle: tr('Tentukan tanggung jawab untuk admin, operator, dan peninjau (hanya baca).'),
        ),
        const SizedBox(height: 18),
        DesktopPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      tr('Matriks izin'),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => onManageUsers(),
                    icon: const Icon(Icons.manage_accounts_outlined),
                    label: Text(tr('Pengguna')),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                tr('Setiap peran di bawah menjelaskan apa yang dapat ditampilkan, diubah, dan dikirim terminal selama pengguna tersebut masuk.'),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 18),
              ...roles.map(
                (role) => Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1B2236) : const Color(0xFFFBFBFE),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: isDark ? const Color(0xFF2A314B) : const Color(0xFFECEFF6),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: const Color(0xFF006C5A).withValues(alpha: isDark ? 0.18 : 0.08),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(Icons.shield_rounded, color: Color(0xFF006C5A)),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  tr(role.name),
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: isDark ? Colors.white : const Color(0xFF1F2533),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  tr('{count} izin menu dikonfigurasi', {'count': role.permissions.length}),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: role.permissions
                            .map(
                              (permission) => Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF232B45) : const Color(0xFFF2EEFF),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  tr(permission),
                                  style: TextStyle(
                                    color: isDark ? const Color(0xFFD3D8FF) : const Color(0xFF006C5A),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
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
