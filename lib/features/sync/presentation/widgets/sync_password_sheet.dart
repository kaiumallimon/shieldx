import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/widgets/app_text_field.dart';

/// Master-password prompt for sync sign-in/register, matching the
/// biometric confirm sheet. Returns the entered password, or null.
class SyncPasswordSheet extends StatefulWidget {
  const SyncPasswordSheet({
    super.key,
    required this.title,
    required this.body,
    required this.actionLabel,
    this.destructive = false,
  });

  final String title;
  final String body;
  final String actionLabel;
  final bool destructive;

  @override
  State<SyncPasswordSheet> createState() => _SyncPasswordSheetState();
}

class _SyncPasswordSheetState extends State<SyncPasswordSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(_controller.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            widget.body,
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
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _submit,
            style: widget.destructive
                ? FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFD70015),
                    foregroundColor: Colors.white,
                  )
                : null,
            child: Text(widget.actionLabel),
          ),
        ],
      ),
    );
  }
}

/// Email + master password sheet for restoring a synced vault on a
/// fresh install. Returns (email, password), or null.
class RestoreSyncSheet extends StatefulWidget {
  const RestoreSyncSheet({super.key});

  @override
  State<RestoreSyncSheet> createState() => _RestoreSyncSheetState();
}

class _RestoreSyncSheetState extends State<RestoreSyncSheet> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    final email = _email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    if (_password.text.isEmpty) {
      setState(() => _error = 'Enter your master password.');
      return;
    }
    Navigator.of(context).pop((email, _password.text));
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
          Text('Restore from sync', style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            'Sign in with the email and master password you used for '
            'sync. Your encrypted vault downloads and unlocks on this '
            'device.',
            style: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          AppTextField(
            controller: _email,
            label: 'Email',
            hintText: 'you@example.com',
            prefixIcon: FluentIcons.mail_24_regular,
            keyboardType: TextInputType.emailAddress,
            autofocus: true,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _password,
            label: 'Master password',
            prefixIcon: FluentIcons.lock_closed_24_regular,
            obscureText: true,
            showVisibilityToggle: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(color: Color(0xFFD70015), fontSize: 13),
            ),
          ],
          const SizedBox(height: 18),
          FilledButton(onPressed: _submit, child: const Text('Restore')),
        ],
      ),
    );
  }
}
