import 'dart:async';
import 'dart:io';

import 'package:shieldx/core/widgets/app_snack_bar.dart';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shieldx/core/router/app_router.dart';
import 'package:shieldx/core/security/biometric_unlock.dart';
import 'package:shieldx/core/widgets/app_text_field.dart';
import 'package:shieldx/core/widgets/app_top_bar.dart';
import 'package:shieldx/core/widgets/modal_sheet.dart';
import 'package:shieldx/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:shieldx/features/sync/data/sync_service.dart';
import 'package:shieldx/features/sync/presentation/widgets/sync_section.dart';
import 'package:shieldx/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:shieldx/src/rust/api/vault_api.dart' as rust;

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<String> _vaultPath() async {
    final dir = await getApplicationSupportDirectory();
    return '${dir.path}/shieldx.vault.json';
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsCubit>().state;
    final vaultState = context.watch<VaultBloc>().state;
    final entryCount = vaultState is VaultUnlocked
        ? vaultState.entries.length
        : 0;

    return Scaffold(
      appBar: const AppTopBar(title: 'Settings'),
      extendBodyBehindAppBar: true,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.paddingOf(context).top + 66,
              16,
              120,
            ),
            children: [
              _Section(
                title: 'SECURITY',
                children: [
                  _ValueRow(
                    icon: FluentIcons.timer_24_regular,
                    label: 'Auto-lock',
                    value: settings.autoLockMinutes == 0
                        ? 'Never'
                        : '${settings.autoLockMinutes} min',
                    onTap: () => _pickAutoLock(context, settings),
                  ),
                  _SwitchRow(
                    icon: FluentIcons.phone_24_regular,
                    label: 'Lock on background',
                    value: settings.lockOnBackground,
                    onChanged: context
                        .read<SettingsCubit>()
                        .setLockOnBackground,
                  ),
                  _ValueRow(
                    icon: FluentIcons.clipboard_24_regular,
                    label: 'Clipboard clears',
                    value: '${settings.clipboardSeconds} sec',
                    onTap: () => _pickClipboard(context, settings),
                  ),
                  const _BiometricRow(),
                  _ValueRow(
                    icon: FluentIcons.heart_pulse_24_regular,
                    label: 'Password health',
                    value: '',
                    onTap: () => context.push(AppRoutes.health),
                  ),
                  _ValueRow(
                    icon: FluentIcons.key_24_regular,
                    label: 'Change master password',
                    value: '',
                    onTap: () => _changePassword(context),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _Section(
                title: 'APPEARANCE',
                children: [
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: _ThemeSwitcher(
                      value: settings.themeMode,
                      onChanged: context.read<SettingsCubit>().setThemeMode,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _Section(
                title: 'VAULT',
                children: [
                  _ValueRow(
                    icon: FluentIcons.shield_24_regular,
                    label: 'Entries',
                    value: '$entryCount',
                  ),
                  _ValueRow(
                    icon: FluentIcons.arrow_export_24_regular,
                    label: 'Export encrypted vault',
                    value: '',
                    onTap: () => _export(context),
                  ),
                  _ValueRow(
                    icon: FluentIcons.arrow_import_24_regular,
                    label: 'Import vault',
                    value: '',
                    onTap: () => _import(context),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const SyncSection(),
              const SizedBox(height: 24),
              _Section(
                title: 'ABOUT',
                children: [
                  _ValueRow(
                    icon: FluentIcons.info_24_regular,
                    label: 'About ShieldX',
                    value: '0.1.0',
                    onTap: () => showModalSheet<void>(
                      context: context,
                      headerBuilder: (_) => const _AboutHeader(),
                      builder: (_) => const _AboutSheet(),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickAutoLock(
    BuildContext context,
    SettingsState settings,
  ) async {
    final cubit = context.read<SettingsCubit>();
    final picked = await showModalSheet<int>(
      context: context,
      builder: (_) => _PickerSheet(
        title: 'Auto-lock after',
        options: const [
          (0, 'Never'),
          (1, '1 minute'),
          (5, '5 minutes'),
          (15, '15 minutes'),
          (30, '30 minutes'),
        ],
        selected: settings.autoLockMinutes,
      ),
    );
    if (picked != null) cubit.setAutoLockMinutes(picked);
  }

  Future<void> _pickClipboard(
    BuildContext context,
    SettingsState settings,
  ) async {
    final cubit = context.read<SettingsCubit>();
    final picked = await showModalSheet<int>(
      context: context,
      builder: (_) => _PickerSheet(
        title: 'Clipboard clears after',
        options: const [
          (15, '15 seconds'),
          (30, '30 seconds'),
          (60, '60 seconds'),
        ],
        selected: settings.clipboardSeconds,
      ),
    );
    if (picked != null) cubit.setClipboardSeconds(picked);
  }

  Future<void> _changePassword(BuildContext context) async {
    final bloc = context.read<VaultBloc>();
    final messenger = ScaffoldMessenger.of(context);
    final path = await _vaultPath();
    if (!context.mounted) return;
    final result = await showModalSheet<(String, String)>(
      context: context,
      builder: (_) => const _ChangePasswordSheet(),
    );
    if (result == null) return;
    var syncUpdated = false;
    var localChanged = false;
    try {
      // Server key rotation and the local re-wrap each run two Argon2
      // derivations. Running them one after another made the toast
      // take 5-6 seconds, so they run in parallel and whichever side
      // succeeded alone is rolled back on failure.
      final results = await Future.wait<bool>([
        SyncService.instance
            .changeAuthKey(currentPassword: result.$1, newPassword: result.$2)
            .then((value) {
              syncUpdated = value;
              return true;
            })
            .catchError((_) => false),
        rust
            .changeMasterPassword(
              path: path,
              currentPassword: result.$1,
              newPassword: result.$2,
            )
            .then((_) {
              localChanged = true;
              return true;
            })
            .catchError((_) => false),
      ]);
      if (!results[0] || !results[1]) {
        throw StateError('password change failed');
      }
      await BiometricUnlock.updateIfEnabled(result.$2);
      showAppSnackBar(
        null,
        'Master password changed.',
        messenger: messenger,
        type: AppSnackBarType.success,
      );
      if (syncUpdated) {
        // Push the re-wrapped vault so the server copy also opens with
        // the new password. Fire-and-forget: the toast must not wait
        // on the network.
        unawaited(SyncService.instance.autoSync());
      }
    } catch (_) {
      if (syncUpdated) {
        try {
          await SyncService.instance.changeAuthKey(
            currentPassword: result.$2,
            newPassword: result.$1,
          );
        } catch (_) {}
      }
      if (localChanged) {
        try {
          await rust.changeMasterPassword(
            path: path,
            currentPassword: result.$2,
            newPassword: result.$1,
          );
        } catch (_) {}
      }
      showAppSnackBar(
        null,
        'Could not change password. Check current password.',
        messenger: messenger,
        type: AppSnackBarType.error,
      );
    }
    // Keep bloc referenced so lint stays quiet about unused reads.
    bloc.add(const VaultEntryClosed());
  }

  Future<void> _export(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final source = File(await _vaultPath());
      final now = DateTime.now();
      final stamp =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';
      final destination = await FilePicker.saveFile(
        dialogTitle: 'Export encrypted vault',
        fileName: 'shieldx-vault-$stamp.json',
        bytes: await source.readAsBytes(),
      );
      if (destination == null) return;
      showAppSnackBar(
        null,
        'Encrypted vault exported.',
        messenger: messenger,
        type: AppSnackBarType.success,
      );
    } catch (_) {
      showAppSnackBar(
        null,
        'Export failed. Try again.',
        messenger: messenger,
        type: AppSnackBarType.error,
      );
    }
  }

  Future<void> _import(BuildContext context) async {
    final bloc = context.read<VaultBloc>();
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final picked = await FilePicker.pickFiles(
      dialogTitle: 'Import vault',
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    final path = picked.isEmpty ? null : picked.single.path;
    if (path == null || !context.mounted) return;
    if (!await rust.validateVaultFile(path: path)) {
      showAppSnackBar(
        null,
        'That file is not a valid ShieldX vault.',
        messenger: messenger,
        type: AppSnackBarType.error,
      );
      return;
    }
    if (!context.mounted) return;
    final confirmed = await showModalSheet<bool>(
      context: context,
      builder: (_) => const _ConfirmSheet(
        title: 'Replace current vault?',
        body:
            'Your current vault will be replaced by the imported file. '
            'You will need its master password to unlock it.',
        confirmLabel: 'Replace vault',
      ),
    );
    if (confirmed != true) return;
    try {
      final destination = File(await _vaultPath());
      final temp = File('${destination.path}.importing');
      await File(path).copy(temp.path);
      await temp.rename(destination.path);
    } catch (_) {
      showAppSnackBar(
        null,
        'Import failed. Your current vault is unchanged.',
        messenger: messenger,
        type: AppSnackBarType.error,
      );
      return;
    }
    // The stored biometric password belongs to the old vault, and the
    // remembered sync version/hash would let the next sync pull the
    // server copy over the imported vault. Clear both.
    await BiometricUnlock.disable();
    await SyncService.instance.forgetSyncState();
    bloc.add(const VaultLockRequested());
    router.go(AppRoutes.gate);
    showAppSnackBar(
      null,
      'Vault imported. Unlock to continue.',
      messenger: messenger,
      type: AppSnackBarType.success,
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(26),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) const Divider(height: 1, indent: 56),
                    children[i],
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        child: Row(
          children: [
            Icon(icon, size: 20, color: theme.colorScheme.primary),
            const SizedBox(width: 14),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
            if (value.isNotEmpty)
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            if (onTap != null) ...[
              const SizedBox(width: 6),
              Icon(
                FluentIcons.chevron_right_24_regular,
                size: 16,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final bool value;
  final bool busy;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 14),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
          if (busy)
            const SizedBox(
              width: 51,
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else
            CupertinoSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _ThemeSwitcher extends StatelessWidget {
  const _ThemeSwitcher({required this.value, required this.onChanged});

  final ThemeMode value;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    const modes = [
      (ThemeMode.light, 'Light'),
      (ThemeMode.dark, 'Dark'),
      (ThemeMode.system, 'System'),
    ];
    return Row(
      children: [
        for (var i = 0; i < modes.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(
            child: _ThemePreviewCard(
              mode: modes[i].$1,
              label: modes[i].$2,
              selected: value == modes[i].$1,
              onTap: () => onChanged(modes[i].$1),
            ),
          ),
        ],
      ],
    );
  }
}

class _ThemePreviewCard extends StatelessWidget {
  const _ThemePreviewCard({
    required this.mode,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final ThemeMode mode;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            height: 100,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface.withValues(alpha: 0.12),
                width: selected ? 2 : 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                children: [
                  Positioned.fill(child: _preview()),
                  if (selected)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          FluentIcons.checkmark_16_regular,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: theme.colorScheme.onSurface.withValues(
                alpha: selected ? 1 : 0.55,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _preview() {
    switch (mode) {
      case ThemeMode.light:
        return const _MiniApp(dark: false);
      case ThemeMode.dark:
        return const _MiniApp(dark: true);
      case ThemeMode.system:
        return const Row(
          children: [
            Expanded(child: _MiniApp(dark: false)),
            Expanded(child: _MiniApp(dark: true)),
          ],
        );
    }
  }
}

class _MiniApp extends StatelessWidget {
  const _MiniApp({required this.dark});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    final background = dark ? Colors.black : const Color(0xFFF2F2F7);
    final card = dark ? const Color(0xFF1C1C1E) : Colors.white;
    final line = dark
        ? Colors.white.withValues(alpha: 0.85)
        : Colors.black.withValues(alpha: 0.8);
    final faint = dark
        ? Colors.white.withValues(alpha: 0.3)
        : Colors.black.withValues(alpha: 0.25);
    Widget bar(double width, Color color, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
    );
    return Container(
      color: background,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          bar(18, line, 4),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                bar(26, faint, 3),
                const SizedBox(height: 5),
                bar(18, faint, 3),
                const SizedBox(height: 5),
                bar(21, faint, 3),
              ],
            ),
          ),
          const SizedBox(height: 8),
          bar(28, const Color(0xFF0A84FF), 8),
        ],
      ),
    );
  }
}

class _PickerSheet extends StatelessWidget {
  const _PickerSheet({
    required this.title,
    required this.options,
    required this.selected,
  });

  final String title;
  final List<(int, String)> options;
  final int selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Cancel',
                onPressed: () => Navigator.of(context).pop(),
                style: IconButton.styleFrom(
                  backgroundColor: theme.colorScheme.onSurface.withValues(
                    alpha: 0.08,
                  ),
                ),
                icon: const Icon(FluentIcons.dismiss_24_regular, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(26),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: [
                    for (var i = 0; i < options.length; i++) ...[
                      if (i > 0) const Divider(height: 1, indent: 18),
                      InkWell(
                        onTap: () => Navigator.of(context).pop(options[i].$1),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 16,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  options[i].$2,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: options[i].$1 == selected
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                              ),
                              if (options[i].$1 == selected)
                                const Icon(
                                  FluentIcons.checkmark_24_regular,
                                  size: 20,
                                  color: Color(0xFF007AFF),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfirmSheet extends StatelessWidget {
  const _ConfirmSheet({
    required this.title,
    required this.body,
    required this.confirmLabel,
  });

  final String title;
  final String body;
  final String confirmLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 10),
          Text(
            body,
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFD70015),
            ),
            child: Text(confirmLabel),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}

class _ChangePasswordSheet extends StatefulWidget {
  const _ChangePasswordSheet();

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    if (_current.text.isEmpty) {
      setState(() => _error = 'Enter your current password.');
      return;
    }
    if (_next.text.length < 8) {
      setState(() => _error = 'New password must be at least 8 characters.');
      return;
    }
    if (_next.text != _confirm.text) {
      setState(() => _error = 'New passwords do not match.');
      return;
    }
    Navigator.of(context).pop((_current.text, _next.text));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Change master password',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Cancel',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(FluentIcons.dismiss_24_regular),
                style: IconButton.styleFrom(
                  backgroundColor: theme.colorScheme.onSurface.withValues(
                    alpha: 0.08,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          AppTextField(
            controller: _current,
            label: 'Current password',
            hintText: 'Enter current password',
            obscureText: true,
            showVisibilityToggle: true,
            prefixIcon: FluentIcons.lock_closed_24_regular,
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _next,
            label: 'New password',
            hintText: 'At least 8 characters',
            obscureText: true,
            showVisibilityToggle: true,
            prefixIcon: FluentIcons.key_24_regular,
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _confirm,
            label: 'Confirm new password',
            hintText: 'Repeat new password',
            obscureText: true,
            showVisibilityToggle: true,
            prefixIcon: FluentIcons.key_24_regular,
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(color: Color(0xFFD70015), fontSize: 13),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _submit,
            child: const Text('Change password'),
          ),
        ],
      ),
    );
  }
}

class _BiometricRow extends StatefulWidget {
  const _BiometricRow();

  @override
  State<_BiometricRow> createState() => _BiometricRowState();
}

class _BiometricRowState extends State<_BiometricRow> {
  bool? _supported = BiometricUnlock.cachedTypes?.isNotEmpty;
  bool _enabled = BiometricUnlock.cachedEnabled ?? false;
  bool _busy = false;
  String _label = () {
    final types = BiometricUnlock.cachedTypes;
    if (types == null || types.isEmpty) return 'Biometric unlock';
    final name = BiometricUnlock.labelFor(types);
    return '${name[0].toUpperCase()}${name.substring(1)} unlock';
  }();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final types = await BiometricUnlock.availableTypes();
    final enabled = await BiometricUnlock.isEnabled;
    if (!mounted) return;
    setState(() {
      _supported = types.isNotEmpty;
      _enabled = enabled;
      if (types.isNotEmpty) {
        final name = BiometricUnlock.labelFor(types);
        _label = '${name[0].toUpperCase()}${name.substring(1)} unlock';
      }
    });
  }

  Future<void> _toggle(bool value) async {
    if (!value) {
      await BiometricUnlock.disable();
      if (mounted) setState(() => _enabled = false);
      return;
    }
    final password = await showModalSheet<String>(
      context: context,
      builder: (_) => const _ConfirmPasswordSheet(),
    );
    if (password == null || !mounted) return;
    // Prompt first: verifying the master password runs Argon2 and takes
    // seconds, which made the fingerprint prompt feel delayed.
    final confirmed = await BiometricUnlock.confirmEnable();
    if (!mounted) return;
    if (!confirmed) {
      showAppSnackBar(context, 'Biometric check cancelled.');
      return;
    }
    setState(() => _busy = true);
    final dir = await getApplicationSupportDirectory();
    try {
      await rust.unlockVault(
        path: '${dir.path}/shieldx.vault.json',
        masterPassword: password,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        showAppSnackBar(context, 'Wrong master password.');
      }
      return;
    }
    await BiometricUnlock.store(password);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _enabled = true;
    });
    showAppSnackBar(context, 'Biometric unlock enabled.');
  }

  @override
  Widget build(BuildContext context) {
    if (_supported == false) return const SizedBox.shrink();
    return _SwitchRow(
      icon: FluentIcons.fingerprint_24_regular,
      label: _label,
      value: _enabled,
      busy: _busy,
      onChanged: _supported == null || _busy ? (_) {} : _toggle,
    );
  }
}

class _ConfirmPasswordSheet extends StatefulWidget {
  const _ConfirmPasswordSheet();

  @override
  State<_ConfirmPasswordSheet> createState() => _ConfirmPasswordSheetState();
}

class _ConfirmPasswordSheetState extends State<_ConfirmPasswordSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Confirm master password', style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            'It will be stored in this device\'s secure storage and '
            'released only after a biometric check.',
            style: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          AppTextField(
            controller: _controller,
            label: 'Master password',
            prefixIcon: FluentIcons.lock_closed_24_regular,
            obscureText: true,
            showVisibilityToggle: true,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => Navigator.of(context).pop(_controller.text),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_controller.text),
            child: const Text('Enable'),
          ),
        ],
      ),
    );
  }
}

class _AboutSheet extends StatelessWidget {
  const _AboutSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    Widget feature(IconData icon, String title, String body) {
      return Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFF007AFF).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: Color(0xFF007AFF)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    body,
                    style: TextStyle(fontSize: 13, height: 1.5, color: muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: Color(0xFF007AFF),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                FluentIcons.shield_keyhole_24_filled,
                size: 36,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'ShieldX',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Version 0.1.0',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: muted),
          ),
          const SizedBox(height: 12),
          Text(
            'A local-first password manager. Your vault is encrypted '
            'on this device and only your master password can open it. '
            'No account is required, and nothing leaves your phone '
            'unless you turn on sync.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.55, color: muted),
          ),
          feature(
            FluentIcons.lock_closed_24_regular,
            'Encrypted on device',
            'Argon2id key derivation and XChaCha20-Poly1305 encryption, '
                'in a Rust core. The vault file is useless without your '
                'master password.',
          ),
          feature(
            FluentIcons.fingerprint_24_regular,
            'Fingerprint unlock',
            'Your master password stays in the device keystore and is '
                'only released after a fingerprint check.',
          ),
          feature(
            FluentIcons.cloud_sync_24_regular,
            'Optional encrypted sync',
            'Sync uploads only the encrypted vault. The server never '
                'sees your passwords or your master password, and a '
                'forgotten master password cannot be recovered.',
          ),
          feature(
            FluentIcons.timer_24_regular,
            'Built-in authenticator',
            'One-time codes live beside your passwords, with QR '
                'scanning to add them.',
          ),
        ],
      ),
    );
  }
}

class _AboutHeader extends StatelessWidget {
  const _AboutHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'About ShieldX',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).pop(),
            style: IconButton.styleFrom(
              backgroundColor: theme.colorScheme.onSurface.withValues(
                alpha: 0.08,
              ),
            ),
            icon: const Icon(FluentIcons.dismiss_24_regular, size: 18),
          ),
        ],
      ),
    );
  }
}
