import 'dart:io';

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shieldx/core/router/app_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/security/biometric_unlock.dart';
import 'package:shieldx/core/widgets/app_text_field.dart';
import 'package:shieldx/core/widgets/modal_sheet.dart';
import 'package:shieldx/core/widgets/shieldx_mark.dart';
import 'package:shieldx/core/widgets/app_loading.dart';
import 'package:shieldx/core/widgets/app_snack_bar.dart';
import 'package:shieldx/features/sync/data/sync_service.dart';
import 'package:shieldx/features/vault/data/datasources/vault_local_data_source.dart';
import 'package:shieldx/features/sync/presentation/widgets/sync_password_sheet.dart';
import 'package:shieldx/features/vault/presentation/bloc/vault_bloc.dart';

class VaultGatePage extends StatelessWidget {
  const VaultGatePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<VaultBloc, VaultState>(
      listenWhen: (previous, current) =>
          previous is! VaultUnlocked && current is VaultUnlocked,
      listener: (context, state) => context.go(AppRoutes.vault),
      builder: (context, state) {
        return switch (state) {
          VaultLoading() => const Scaffold(body: Center(child: AppLoading())),
          VaultLocked() => _LockedView(state: state),
          VaultUnlocked() => const Scaffold(body: Center(child: AppLoading())),
        };
      },
    );
  }
}

class _LockedView extends StatefulWidget {
  const _LockedView({required this.state});

  final VaultLocked state;

  @override
  State<_LockedView> createState() => _LockedViewState();
}

class _LockedViewState extends State<_LockedView> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  String? _localError;
  String? _biometricLabel;
  bool _restoring = false;
  // First-install flow: welcome -> createAccount | offline.
  String _mode = 'welcome';
  bool? _onboardingSeen;
  int _onboardingPage = 0;
  final _onboardingController = PageController();
  final _emailController = TextEditingController();
  bool _creatingAccount = false;

  @override
  void initState() {
    super.initState();
    if (widget.state.exists) {
      _checkBiometric();
    } else {
      _loadOnboarding();
    }
  }

  Future<File> _onboardingFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/shieldx.onboarding.json');
  }

  Future<void> _loadOnboarding() async {
    var seen = false;
    try {
      seen = await (await _onboardingFile()).exists();
    } catch (_) {}
    if (mounted) setState(() => _onboardingSeen = seen);
  }

  Future<void> _finishOnboarding() async {
    try {
      await (await _onboardingFile()).writeAsString('{"seen":true}');
    } catch (_) {}
    if (mounted) setState(() => _onboardingSeen = true);
  }

  Future<void> _checkBiometric() async {
    final types = await BiometricUnlock.availableTypes();
    if (types.isEmpty || !await BiometricUnlock.isEnabled) return;
    if (!mounted) return;
    setState(() => _biometricLabel = BiometricUnlock.labelFor(types));
    _biometricUnlock();
  }

  Future<void> _biometricUnlock() async {
    FocusScope.of(context).unfocus();
    final password = await BiometricUnlock.unlockPassword();
    if (password == null) {
      final error = BiometricUnlock.lastError;
      if (error != null && mounted) {
        showAppSnackBar(context, error, type: AppSnackBarType.error);
      }
      return;
    }
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    context.read<VaultBloc>().add(VaultUnlockSubmitted(password));
  }

  Future<void> _restoreFromSync() async {
    final credentials = await showModalSheet<(String, String)>(
      context: context,
      builder: (_) => const RestoreSyncSheet(),
    );
    if (credentials == null || !mounted) return;
    setState(() {
      _restoring = true;
      _localError = null;
    });
    try {
      await SyncService.instance.restore(credentials.$1, credentials.$2);
      if (!mounted) return;
      // Vault file now exists and is unlocked in Rust; go through the
      // normal unlock event so bloc state and entries load.
      context.read<VaultBloc>().add(VaultUnlockSubmitted(credentials.$2));
    } on SyncException catch (error) {
      if (mounted) setState(() => _localError = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _localError =
              'Could not restore. Check your email and master password.',
        );
      }
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    _emailController.dispose();
    _onboardingController.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    final password = _passwordController.text;
    if (password.length < 8) {
      setState(
        () => _localError = 'Use at least 8 characters. Longer is stronger.',
      );
      return;
    }
    if (!widget.state.exists && password != _confirmController.text) {
      setState(() => _localError = 'Passwords do not match.');
      return;
    }
    setState(() => _localError = null);
    context.read<VaultBloc>().add(
      widget.state.exists
          ? VaultUnlockSubmitted(password)
          : VaultCreateSubmitted(password),
    );
  }

  Future<void> _createAccount() async {
    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _localError = 'Enter a valid email address.');
      return;
    }
    if (password.length < 8) {
      setState(
        () => _localError = 'Use at least 8 characters. Longer is stronger.',
      );
      return;
    }
    if (password != _confirmController.text) {
      setState(() => _localError = 'Passwords do not match.');
      return;
    }
    setState(() {
      _creatingAccount = true;
      _localError = null;
    });
    try {
      final vault = VaultLocalDataSource();
      await vault.createVault(password);
      await vault.unlockVault(password);
      try {
        await SyncService.instance.register(email, password);
      } on SyncException catch (error) {
        // Local vault exists and is unlocked; let them in and surface
        // the sync problem instead of trapping them on this screen.
        if (mounted) {
          showAppSnackBar(context, error.message, type: AppSnackBarType.error);
        }
      }
      if (!mounted) return;
      context.read<VaultBloc>().add(VaultUnlockSubmitted(password));
    } catch (_) {
      if (mounted) {
        setState(() => _localError = 'Could not create the vault. Try again.');
      }
    } finally {
      if (mounted) setState(() => _creatingAccount = false);
    }
  }

  Widget _onboarding(BuildContext context) {
    final theme = Theme.of(context);
    final pages = <(IconData, String, String)>[
      (
        FluentIcons.shield_keyhole_24_regular,
        'Your vault, encrypted',
        'Passwords and 2FA codes are encrypted on this device with '
            'Argon2id and XChaCha20. Only your master password opens '
            'the vault.',
      ),
      (
        FluentIcons.fingerprint_24_regular,
        'Unlock in a tap',
        'Use your fingerprint to unlock, generate strong passwords, '
            'and keep one-time codes beside the accounts they '
            'protect.',
      ),
      (
        FluentIcons.cloud_sync_24_regular,
        'Sync, or stay offline',
        'Create an account to back up your encrypted vault and '
            'restore it on a new phone. The server only ever stores '
            'the encrypted file. Or use ShieldX fully offline.',
      ),
    ];
    final last = _onboardingPage == pages.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const ShieldXMark(size: 34),
                      const SizedBox(width: 10),
                      Text(
                        'ShieldX',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: _finishOnboarding,
                        child: const Text('Skip'),
                      ),
                    ],
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _onboardingController,
                      itemCount: pages.length,
                      onPageChanged: (index) =>
                          setState(() => _onboardingPage = index),
                      itemBuilder: (context, index) {
                        final (icon, title, body) = pages[index];
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 168,
                              height: 168,
                              decoration: BoxDecoration(
                                color: const Color(0xFF007AFF)
                                    .withValues(alpha: 0.10),
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Container(
                                  width: 112,
                                  height: 112,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF007AFF)
                                        .withValues(alpha: 0.16),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    icon,
                                    size: 54,
                                    color: const Color(0xFF007AFF),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 36),
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              body,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.75,
                                ),
                                height: 1.5,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < pages.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _onboardingPage ? 22 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i == _onboardingPage
                                ? const Color(0xFF007AFF)
                                : theme.colorScheme.onSurface.withValues(
                                    alpha: 0.18,
                                  ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: last
                        ? _finishOnboarding
                        : () => _onboardingController.nextPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOutCubic,
                          ),
                    child: Text(last ? 'Get started' : 'Next'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _welcome(BuildContext context) {
    final theme = Theme.of(context);
    FilledButton tinted({
      required VoidCallback? onPressed,
      required Widget icon,
      required String label,
    }) {
      return FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.12),
          foregroundColor: theme.colorScheme.primary,
          overlayColor: Colors.transparent,
          shadowColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
        ),
        icon: icon,
        label: Text(label),
      );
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
                const Center(child: ShieldXMark(size: 72)),
                const SizedBox(height: 16),
                Text(
                  'ShieldX',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your passwords and 2FA codes, encrypted on this '
                  'device. Create an account to sync them, or keep '
                  'everything offline.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface
                        .withValues(alpha: 0.75),
                    height: 1.4,
                  ),
                ),
                if (_localError != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    _localError!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.red.shade300),
                  ),
                ],
                const SizedBox(height: 28),
                FilledButton.icon(
                  onPressed: _restoring
                      ? null
                      : () => setState(() {
                          _mode = 'createAccount';
                          _localError = null;
                        }),
                  icon: const Icon(FluentIcons.person_add_24_regular, size: 20),
                  label: const Text('Create account'),
                ),
                const SizedBox(height: 12),
                tinted(
                  onPressed: _restoring ? null : _restoreFromSync,
                  icon: _restoring
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: AppLoading(size: 22),
                        )
                      : const Icon(FluentIcons.cloud_sync_24_regular, size: 20),
                  label: 'Sign in',
                ),
                const SizedBox(height: 12),
                tinted(
                  onPressed: _restoring
                      ? null
                      : () => setState(() {
                          _mode = 'offline';
                          _localError = null;
                        }),
                  icon: const Icon(FluentIcons.phone_24_regular, size: 20),
                  label: 'Use offline',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final exists = widget.state.exists;
    final error = _localError ?? widget.state.error;
    if (!exists && _onboardingSeen == null) {
      return const Scaffold(body: Center(child: AppLoading()));
    }
    if (!exists && _onboardingSeen == false) return _onboarding(context);
    if (!exists && _mode == 'welcome') return _welcome(context);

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
                if (!exists) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Material(
                      color: Theme.of(context).colorScheme.surface,
                      shape: CircleBorder(
                        side: BorderSide(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.white.withValues(alpha: 0.14)
                              : Colors.black.withValues(alpha: 0.08),
                        ),
                      ),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _creatingAccount
                            ? null
                            : () => setState(() {
                                _mode = 'welcome';
                                _localError = null;
                              }),
                        child: const SizedBox(
                          width: 48,
                          height: 48,
                          child: Icon(
                            FluentIcons.arrow_left_24_regular,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                const Center(child: ShieldXMark(size: 72)),
                const SizedBox(height: 16),
                Text(
                  'ShieldX',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  exists
                      ? 'Enter your master password to unlock your vault.'
                      : _mode == 'createAccount'
                      ? 'Create your account. Your master password never leaves this device, and there is no recovery if you forget it.'
                      : 'Create a master password. It never leaves this device, and there is no recovery if you forget it.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface
                        .withValues(alpha: 0.75),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 28),
                if (!exists && _mode == 'createAccount') ...[
                  AppTextField(
                    controller: _emailController,
                    label: 'Email',
                    hintText: 'you@example.com',
                    prefixIcon: FluentIcons.mail_24_regular,
                    keyboardType: TextInputType.emailAddress,
                    autofocus: true,
                    enabled: !_creatingAccount,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 14),
                ],
                AppTextField(
                  controller: _passwordController,
                  label: 'Master password',
                  hintText: 'Enter your master password',
                  prefixIcon: FluentIcons.lock_closed_24_regular,
                  obscureText: true,
                  showVisibilityToggle: true,
                  autofocus: exists || _mode == 'offline',
                  enabled: !widget.state.busy && !_creatingAccount,
                  textInputAction: exists
                      ? TextInputAction.done
                      : TextInputAction.next,
                  onSubmitted: (_) {
                    if (exists) _submit();
                  },
                ),
                if (!exists) ...[
                  const SizedBox(height: 14),
                  AppTextField(
                    controller: _confirmController,
                    label: 'Confirm master password',
                    hintText: 'Repeat your master password',
                    prefixIcon: FluentIcons.lock_closed_24_regular,
                    obscureText: true,
                    showVisibilityToggle: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 14),
                  Text(error, style: TextStyle(color: Colors.red.shade300)),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: widget.state.busy || _creatingAccount
                      ? null
                      : (!exists && _mode == 'createAccount'
                            ? _createAccount
                            : _submit),
                  child: widget.state.busy || _creatingAccount
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: AppLoading(size: 22, color: Colors.white),
                        )
                      : Text(
                          exists
                              ? 'Unlock vault'
                              : _mode == 'createAccount'
                              ? 'Create account'
                              : 'Create vault',
                        ),
                ),
                if (exists && _biometricLabel != null) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: widget.state.busy ? null : _biometricUnlock,
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary
                          .withValues(alpha: 0.12),
                      foregroundColor: Theme.of(context).colorScheme.primary,
                      overlayColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      splashFactory: NoSplash.splashFactory,
                    ),
                    icon: const Icon(
                      FluentIcons.fingerprint_24_regular,
                      size: 20,
                    ),
                    label: Text('Unlock with $_biometricLabel'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
