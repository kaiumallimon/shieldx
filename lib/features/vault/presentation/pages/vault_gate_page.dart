import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shieldx/core/router/app_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/security/biometric_unlock.dart';
import 'package:shieldx/core/widgets/app_text_field.dart';
import 'package:shieldx/core/widgets/modal_sheet.dart';
import 'package:shieldx/features/sync/data/sync_service.dart';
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
          VaultLoading() => const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          ),
          VaultLocked() => _LockedView(state: state),
          VaultUnlocked() => const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          ),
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

  @override
  void initState() {
    super.initState();
    if (widget.state.exists) _checkBiometric();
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
    if (password == null || !mounted) return;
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

  @override
  Widget build(BuildContext context) {
    final exists = widget.state.exists;
    final error = _localError ?? widget.state.error;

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
                  FluentIcons.shield_24_regular,
                  size: 56,
                  color: Color(0xFF007AFF),
                ),
                const SizedBox(height: 16),
                Text(
                  'ShieldX',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  exists ? 'Enter your master password to unlock your vault.' : 'Create a master password. It never leaves this device, and there is no recovery if you forget it.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade400, height: 1.4),
                ),
                const SizedBox(height: 28),
                AppTextField(
                  controller: _passwordController,
                  label: 'Master password',
                  hintText: 'Enter your master password',
                  prefixIcon: FluentIcons.lock_closed_24_regular,
                  obscureText: true,
                  showVisibilityToggle: true,
                  autofocus: true,
                  enabled: !widget.state.busy,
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
                  onPressed: widget.state.busy ? null : _submit,
                  child: widget.state.busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : Text(exists ? 'Unlock vault' : 'Create vault'),
                ),
                if (!exists) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: widget.state.busy || _restoring
                        ? null
                        : _restoreFromSync,
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary
                          .withValues(alpha: 0.12),
                      foregroundColor: Theme.of(context).colorScheme.primary,
                      overlayColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      splashFactory: NoSplash.splashFactory,
                    ),
                    icon: _restoring
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(
                            FluentIcons.cloud_sync_24_regular,
                            size: 20,
                          ),
                    label: const Text('Restore from sync'),
                  ),
                ],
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
