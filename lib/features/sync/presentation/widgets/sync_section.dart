import 'dart:io';

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/router/app_router.dart';
import 'package:shieldx/core/widgets/app_loading.dart';
import 'package:shieldx/core/widgets/app_snack_bar.dart';
import 'package:shieldx/core/widgets/app_text_field.dart';
import 'package:shieldx/core/widgets/modal_sheet.dart';
import 'package:shieldx/core/security/biometric_unlock.dart';
import 'package:shieldx/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:shieldx/features/sync/data/sync_service.dart';
import 'package:shieldx/features/vault/data/datasources/vault_local_data_source.dart';
import 'package:shieldx/features/sync/presentation/widgets/sync_password_sheet.dart';
import 'package:shieldx/features/vault/presentation/bloc/vault_bloc.dart';

/// Settings section for optional encrypted sync, styled like the other
/// settings sections (radius-26 surface card, 18px row padding).
class SyncSection extends StatefulWidget {
  const SyncSection({super.key});

  @override
  State<SyncSection> createState() => _SyncSectionState();
}

class _SyncSectionState extends State<SyncSection> {
  final _emailController = TextEditingController();
  SyncAccount? _account;
  bool _loaded = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final account = await SyncService.instance.account();
    if (!mounted) return;
    setState(() {
      _account = account;
      _loaded = true;
    });
  }

  Future<void> _authenticate({required bool register}) async {
    final email = _emailController.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      showAppSnackBar(context, 'Enter a valid email address.');
      return;
    }
    final password = await showModalSheet<String>(
      context: context,
      builder: (_) => SyncPasswordSheet(
        title: register ? 'Create sync account' : 'Sign in to sync',
        body:
            'Use your master password. It never leaves this device; '
            'only your encrypted vault is uploaded.',
        actionLabel: register ? 'Create account' : 'Sign in',
      ),
    );
    if (password == null || password.isEmpty || !mounted) return;
    await _run(() async {
      final outcome = register
          ? await SyncService.instance.register(email, password)
          : await SyncService.instance.signIn(email, password);
      return outcome;
    }, successMessage: register ? 'Sync account created.' : 'Signed in.');
  }

  Future<void> _syncNow() async {
    await _run(
      () => SyncService.instance.syncNow(),
      successMessage: 'Vault synced.',
    );
  }

  Future<void> _signOut() async {
    final confirmed = await showModalSheet<bool>(
      context: context,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Sign out of sync?', style: theme.textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                'Sync will stop on this device until you sign in '
                'again. Your local vault and the server copy stay '
                'as they are.',
                style: TextStyle(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.of(sheetContext).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFD70015),
                  foregroundColor: Colors.white,
                ),
                child: const Text('Sign out'),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: () => Navigator.of(sheetContext).pop(false),
                style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary.withValues(
                    alpha: 0.12,
                  ),
                  foregroundColor: theme.colorScheme.primary,
                  overlayColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  splashFactory: NoSplash.splashFactory,
                ),
                child: const Text('Cancel'),
              ),
            ],
          ),
        );
      },
    );
    if (confirmed != true || !mounted) return;
    await SyncService.instance.signOut();
    if (!mounted) return;
    setState(() => _account = null);
    showAppSnackBar(context, 'Signed out of sync.');
  }

  Future<void> _deleteAccount() async {
    final password = await showModalSheet<String>(
      context: context,
      builder: (_) => const SyncPasswordSheet(
        title: 'Delete sync account?',
        body:
            'This permanently deletes your account everywhere: the '
            'sync account and every encrypted vault copy on the '
            'server, and the local vault and settings on this device. '
            'The app returns to its first-install state. This cannot '
            'be undone. Enter your master password to confirm.',
        actionLabel: 'Delete account',
        destructive: true,
      ),
    );
    if (password == null || password.isEmpty || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final bloc = context.read<VaultBloc>();
    final settings = context.read<SettingsCubit>();
    final router = GoRouter.of(context);
    setState(() => _busy = true);
    try {
      await SyncService.instance.deleteAccount(password);
      // Server is gone; now wipe this device back to first install.
      await VaultLocalDataSource().deleteVaultFile();
      await BiometricUnlock.disable();
      await settings.resetToDefaults();
      try {
        final dir = await getApplicationSupportDirectory();
        final onboarding = File('${dir.path}/shieldx.onboarding.json');
        if (await onboarding.exists()) await onboarding.delete();
      } catch (_) {}
      bloc.add(const VaultLockRequested());
      router.go(AppRoutes.gate);
      showAppSnackBar(null, 'Account deleted.', messenger: messenger);
    } on SyncException catch (error) {
      showAppSnackBar(null, error.message, messenger: messenger);
    } catch (_) {
      showAppSnackBar(
        null,
        'Could not delete account. Try again.',
        messenger: messenger,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _versionHistory() async {
    final picked = await showModalSheet<VaultVersion>(
      context: context,
      headerBuilder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Version history',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(sheetContext).pop(),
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
      },
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: FutureBuilder<List<VaultVersion>>(
            future: SyncService.instance.listVersions(),
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: AppLoading(size: 28)),
                );
              }
              if (snapshot.hasError || (snapshot.data?.isEmpty ?? true)) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    snapshot.hasError
                        ? 'Could not load version history. Try again.'
                        : 'No synced versions yet. Sync once and versions '
                              'will appear here.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                );
              }
              final versions = snapshot.data!;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'The server keeps your last 20 encrypted versions. '
                    'Restoring one replaces the vault on this device '
                    'and becomes the newest version everywhere.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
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
                            for (var i = 0; i < versions.length; i++) ...[
                              if (i > 0) const Divider(height: 1, indent: 18),
                              InkWell(
                                onTap: i == 0
                                    ? null
                                    : () =>
                                          Navigator.of(sheetContext)
                                              .pop(versions[i]),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 16,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Version ${versions[i].version}',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        i == 0
                                            ? 'Current'
                                            : _lastSyncedLabel(
                                                versions[i].updatedAt,
                                              ),
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: theme.colorScheme.onSurface
                                              .withValues(alpha: 0.55),
                                        ),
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
              );
            },
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    final password = await showModalSheet<String>(
      context: context,
      builder: (_) => SyncPasswordSheet(
        title: 'Restore version ${picked.version}?',
        body:
            'This replaces the vault on this device with the version '
            'from ${_lastSyncedLabel(picked.updatedAt)}. Entries added '
            'after that will be gone. Enter your master password to '
            'confirm.',
        actionLabel: 'Restore',
        destructive: true,
      ),
    );
    if (password == null || password.isEmpty || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final bloc = context.read<VaultBloc>();
    setState(() => _busy = true);
    try {
      await SyncService.instance.restoreVersion(picked.version, password);
      bloc.add(const VaultEntriesReloadRequested());
      await _load();
      showAppSnackBar(
        null,
        'Restored version ${picked.version}.',
        messenger: messenger,
      );
    } on SyncException catch (error) {
      showAppSnackBar(null, error.message, messenger: messenger);
    } catch (_) {
      showAppSnackBar(null, 'Restore failed. Try again.', messenger: messenger);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run(
    Future<SyncOutcome> Function() action, {
    required String successMessage,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final bloc = context.read<VaultBloc>();
    final router = GoRouter.of(context);
    setState(() => _busy = true);
    try {
      final outcome = await action();
      await _load();
      if (!mounted) return;
      if (outcome == SyncOutcome.pulledNeedsUnlock) {
        bloc.add(const VaultLockRequested());
        router.go(AppRoutes.gate);
        showAppSnackBar(
          null,
          'Vault updated from another device. Unlock to continue.',
          messenger: messenger,
        );
      } else {
        if (outcome == SyncOutcome.pulled) {
          bloc.add(const VaultEntriesReloadRequested());
        }
        showAppSnackBar(null, successMessage, messenger: messenger);
      }
    } on SyncException catch (error) {
      showAppSnackBar(null, error.message, messenger: messenger);
    } catch (_) {
      showAppSnackBar(null, 'Sync failed. Try again.', messenger: messenger);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _lastSyncedLabel(DateTime? time) {
    if (time == null) return 'Never';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '${time.day} ${months[time.month - 1]}, $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'SYNC',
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
              child: !_loaded
                  ? const Padding(
                      padding: EdgeInsets.all(18),
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: AppLoading(size: 22),
                        ),
                      ),
                    )
                  : _account == null
                  ? _signedOut(theme)
                  : _signedIn(theme, _account!),
            ),
          ),
        ),
      ],
    );
  }

  Widget _signedOut(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Back up your encrypted vault and restore it on a new '
            'phone. The server only ever stores the encrypted file.',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _emailController,
            label: 'Email',
            hintText: 'you@example.com',
            prefixIcon: FluentIcons.mail_24_regular,
            keyboardType: TextInputType.emailAddress,
            enabled: !_busy,
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : () => _authenticate(register: true),
            child: _busy ? _spinner() : const Text('Create account'),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: _busy ? null : () => _authenticate(register: false),
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.primary.withValues(
                alpha: 0.12,
              ),
              foregroundColor: theme.colorScheme.primary,
              overlayColor: Colors.transparent,
              shadowColor: Colors.transparent,
              splashFactory: NoSplash.splashFactory,
            ),
            child: const Text('Sign in'),
          ),
        ],
      ),
    );
  }

  Widget _signedIn(ThemeData theme, SyncAccount account) {
    return Column(
      children: [
        _row(
          theme,
          icon: FluentIcons.mail_24_regular,
          label: account.email,
          value: '',
        ),
        const Divider(height: 1, indent: 56),
        _row(
          theme,
          icon: FluentIcons.cloud_sync_24_regular,
          label: 'Last synced',
          value: _lastSyncedLabel(account.lastSyncedAt),
        ),
        const Divider(height: 1, indent: 56),
        _row(
          theme,
          icon: FluentIcons.arrow_sync_24_regular,
          label: 'Sync now',
          value: '',
          onTap: _busy ? null : _syncNow,
          busy: _busy,
        ),
        const Divider(height: 1, indent: 56),
        _row(
          theme,
          icon: FluentIcons.history_24_regular,
          label: 'Version history',
          value: '',
          onTap: _busy ? null : _versionHistory,
        ),
        const Divider(height: 1, indent: 56),
        _row(
          theme,
          icon: FluentIcons.sign_out_24_regular,
          label: 'Sign out',
          value: '',
          onTap: _busy ? null : _signOut,
          destructive: true,
        ),
        const Divider(height: 1, indent: 56),
        _row(
          theme,
          icon: FluentIcons.delete_24_regular,
          label: 'Delete account',
          value: '',
          onTap: _busy ? null : _deleteAccount,
          destructive: true,
        ),
      ],
    );
  }

  Widget _row(
    ThemeData theme, {
    required IconData icon,
    required String label,
    required String value,
    VoidCallback? onTap,
    bool busy = false,
    bool destructive = false,
  }) {
    final color = destructive
        ? const Color(0xFFD70015)
        : theme.colorScheme.primary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  color: destructive ? color : null,
                ),
              ),
            ),
            if (busy)
              const SizedBox(width: 20, height: 20, child: AppLoading(size: 22))
            else if (value.isNotEmpty)
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                ),
              )
            else if (onTap != null)
              Icon(
                FluentIcons.chevron_right_24_regular,
                size: 16,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
              ),
          ],
        ),
      ),
    );
  }

  Widget _spinner() => const SizedBox(
    width: 20,
    height: 20,
    child: AppLoading(size: 22, color: Colors.white),
  );
}
