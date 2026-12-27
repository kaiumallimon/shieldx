import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shieldx/src/rust/api/vault_api.dart';
import 'package:shieldx/src/rust/frb_generated.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustLib.init();
  runApp(const ShieldXApp());
}

class ShieldXApp extends StatelessWidget {
  const ShieldXApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF22C55E);
    return MaterialApp(
      title: 'ShieldX',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0A0A0B),
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
          surface: const Color(0xFF141416),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF141416),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF26262A)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF26262A)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: seed),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: seed,
            foregroundColor: Colors.black,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      home: const VaultGate(),
    );
  }
}

Future<String> vaultPath() async {
  final directory = await getApplicationSupportDirectory();
  return '${directory.path}${Platform.pathSeparator}shieldx.vault.json';
}

class VaultGate extends StatefulWidget {
  const VaultGate({super.key});

  @override
  State<VaultGate> createState() => _VaultGateState();
}

class _VaultGateState extends State<VaultGate> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  String? _path;
  bool _exists = false;
  bool _loading = true;
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _prepare() async {
    final path = await vaultPath();
    final exists = await vaultExists(path: path);
    if (!mounted) return;
    setState(() {
      _path = path;
      _exists = exists;
      _loading = false;
    });
  }

  Future<void> _submit() async {
    final path = _path;
    if (path == null || _busy) return;

    final password = _passwordController.text;
    if (password.length < 8) {
      setState(() => _error = 'Use at least 8 characters. Longer is stronger.');
      return;
    }
    if (!_exists && password != _confirmController.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      if (_exists) {
        await unlockVault(path: path, masterPassword: password);
      } else {
        await createVault(path: path, masterPassword: password);
      }
      _passwordController.clear();
      _confirmController.clear();
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => EntriesScreen(vaultPath: path)),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _exists
          ? 'Wrong master password, or the vault file is damaged.'
          : 'Could not create the vault. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.shield_outlined,
                  size: 56,
                  color: Color(0xFF22C55E),
                ),
                const SizedBox(height: 16),
                Text(
                  'ShieldX',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  _exists
                      ? 'Enter your master password to unlock your vault.'
                      : 'Create a master password. It never leaves this device, and there is no recovery if you forget it.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade400, height: 1.4),
                ),
                const SizedBox(height: 28),
                TextField(
                  controller: _passwordController,
                  obscureText: _obscure,
                  autofocus: true,
                  textInputAction:
                      _exists ? TextInputAction.done : TextInputAction.next,
                  onSubmitted: (_) {
                    if (_exists) _submit();
                  },
                  decoration: InputDecoration(
                    labelText: 'Master password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
                if (!_exists) ...[
                  const SizedBox(height: 14),
                  TextField(
                    controller: _confirmController,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    decoration: const InputDecoration(
                      labelText: 'Confirm master password',
                      prefixIcon: Icon(Icons.lock_outline),
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    _error!,
                    style: TextStyle(color: Colors.red.shade300),
                  ),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.black,
                          ),
                        )
                      : Text(_exists ? 'Unlock vault' : 'Create vault'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class EntriesScreen extends StatefulWidget {
  const EntriesScreen({super.key, required this.vaultPath});

  final String vaultPath;

  @override
  State<EntriesScreen> createState() => _EntriesScreenState();
}

class _EntriesScreenState extends State<EntriesScreen> {
  List<EntrySummary> _entries = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final entries = await listEntries();
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _loading = false;
    });
  }

  Future<void> _lock() async {
    await lockVault();
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const VaultGate()),
    );
  }

  Future<void> _addEntry() async {
    final title = TextEditingController();
    final username = TextEditingController();
    final password = TextEditingController();
    final url = TextEditingController();
    final notes = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add entry'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: username,
                decoration: const InputDecoration(labelText: 'Username'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: password,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: url,
                decoration: const InputDecoration(labelText: 'URL'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notes,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true && title.text.trim().isNotEmpty) {
      await addEntry(
        path: widget.vaultPath,
        title: title.text,
        username: username.text,
        password: password.text,
        url: url.text,
        notes: notes.text,
      );
      await _load();
    }

    title.dispose();
    username.dispose();
    password.dispose();
    url.dispose();
    notes.dispose();
  }

  Future<void> _showEntry(EntrySummary summary) async {
    final entry = await getEntry(id: summary.id);
    if (!mounted) return;

    var visible = false;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(entry.title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (entry.username.isNotEmpty) Text('Username: ${entry.username}'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      visible ? entry.password : '••••••••••',
                      style: const TextStyle(fontFamily: 'monospace'),
                    ),
                  ),
                  IconButton(
                    onPressed: () =>
                        setDialogState(() => visible = !visible),
                    icon: Icon(
                      visible
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ],
              ),
              if (entry.url.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(entry.url),
              ],
              if (entry.notes.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(entry.notes),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await deleteEntry(path: widget.vaultPath, id: entry.id);
                if (context.mounted) Navigator.pop(context);
                await _load();
              },
              child: const Text('Delete'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ShieldX'),
        actions: [
          IconButton(
            tooltip: 'Lock vault',
            onPressed: _lock,
            icon: const Icon(Icons.lock_outline),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addEntry,
        icon: const Icon(Icons.add),
        label: const Text('Add entry'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _entries.isEmpty
              ? Center(
                  child: Text(
                    'Your vault is empty.\nAdd your first entry.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade400, height: 1.5),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _entries.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final entry = _entries[index];
                    return Card(
                      color: const Color(0xFF141416),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: Color(0xFF26262A)),
                      ),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFF1C2A20),
                          child: Icon(
                            Icons.key_outlined,
                            color: Color(0xFF22C55E),
                          ),
                        ),
                        title: Text(entry.title),
                        subtitle: entry.username.isEmpty
                            ? null
                            : Text(entry.username),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showEntry(entry),
                      ),
                    );
                  },
                ),
    );
  }
}
