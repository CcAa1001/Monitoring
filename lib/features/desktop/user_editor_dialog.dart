part of 'desktop_shell_screen_v2.dart';

class UserEditorDialog extends StatefulWidget {
  const UserEditorDialog({super.key, required this.repository, this.user});

  final InventoryRepository repository;
  final AppUser? user;

  @override
  State<UserEditorDialog> createState() => _UserEditorDialogState();
}

class _UserEditorDialogState extends State<UserEditorDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _badgeController;
  late final TextEditingController _passwordController;
  late UserRole _role;
  late bool _isActive;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user?.name ?? '');
    _badgeController = TextEditingController(text: widget.user?.badgeId ?? '');
    _passwordController = TextEditingController();
    _role = widget.user?.role ?? UserRole.operator;
    _isActive = widget.user?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _badgeController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_nameController.text.trim().isEmpty ||
        _badgeController.text.trim().isEmpty ||
        (widget.user == null && _passwordController.text.trim().isEmpty)) {
      setState(() => _error = tr('Lengkapi nama, ID badge, dan kata sandi pengguna baru.'));
      return;
    }
    if (AppConfig.researchServer && _passwordController.text.isNotEmpty && _passwordController.text.length < 8) {
      setState(() => _error = 'Gunakan minimal 8 karakter untuk kata sandi.');
      return;
    }
    final user = AppUser(
      id: widget.user?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      name: _nameController.text.trim(),
      badgeId: _badgeController.text.trim().toUpperCase(),
      password: _passwordController.text,
      role: _role,
      isActive: _isActive,
    );

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.user == null) {
        await widget.repository.addUser(user);
      } else {
        await widget.repository.updateUser(user);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = tr('Gagal menyimpan. Periksa ID badge dan sambungan.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.user == null ? tr('Tambah pengguna') : tr('Ubah pengguna')),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _DialogField(controller: _nameController, label: tr('Nama lengkap')),
            const SizedBox(height: 10),
            _DialogField(controller: _badgeController, label: tr('ID badge')),
            const SizedBox(height: 10),
            TextField(
              controller: _passwordController,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: widget.user == null ? tr('Kata sandi') : tr('Kata sandi baru (opsional)'),
              ),
            ),
            if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 10),
            DropdownButtonFormField<UserRole>(
              initialValue: _role,
              items: <DropdownMenuItem<UserRole>>[
                const DropdownMenuItem(value: UserRole.admin, child: Text('Admin')),
                const DropdownMenuItem(value: UserRole.operator, child: Text('Operator')),
                DropdownMenuItem(value: UserRole.viewer, child: Text(tr('Peninjau'))),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _role = value;
                  });
                }
              },
              decoration: InputDecoration(labelText: tr('Peran')),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Aktif')),
              value: _isActive,
              onChanged: (value) {
                setState(() {
                  _isActive = value;
                });
              },
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Batal'))),
        FilledButton(onPressed: _saving ? null : _save, child: Text(tr('Simpan'))),
      ],
    );
  }
}

class _DialogField extends StatelessWidget {
  const _DialogField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(labelText: label),
    );
  }
}
