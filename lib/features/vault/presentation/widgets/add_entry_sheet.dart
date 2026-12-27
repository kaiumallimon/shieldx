import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/widgets/app_text_field.dart';
import 'package:shieldx/core/widgets/sliding_pills.dart';
import 'package:shieldx/core/widgets/modal_sheet.dart';
import 'package:shieldx/features/vault/domain/entities/vault_entry.dart';
import 'package:shieldx/features/generator/presentation/widgets/password_strength.dart';
import 'package:shieldx/features/totp/presentation/pages/qr_scanner_page.dart';
import 'package:shieldx/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:shieldx/src/rust/api/generator_api.dart';

Future<void> showAddEntrySheet(
  BuildContext context, {
  String? initialPassword,
  bool totpOnly = false,
}) async {
  final bloc = context.read<VaultBloc>();

  final entry = await showModalSheet<NewVaultEntry>(
    context: context,
    builder: (_) =>
        _AddEntrySheet(initialPassword: initialPassword, totpOnly: totpOnly),
  );

  if (entry != null && entry.title.trim().isNotEmpty) {
    bloc.add(VaultEntryAdded(entry));
  }
}

Future<void> showEditEntrySheet(
  BuildContext context,
  VaultEntryDetails existing, {
  bool titleUsernameOnly = false,
}) async {
  final bloc = context.read<VaultBloc>();

  final entry = await showModalSheet<NewVaultEntry>(
    context: context,
    builder: (_) => _AddEntrySheet(
      existing: existing,
      titleUsernameOnly: titleUsernameOnly,
    ),
  );

  if (entry != null && entry.title.trim().isNotEmpty) {
    bloc.add(VaultEntryUpdated(existing.id, entry));
  }
}

class _AddEntrySheet extends StatefulWidget {
  const _AddEntrySheet({
    this.existing,
    this.initialPassword,
    this.totpOnly = false,
    this.titleUsernameOnly = false,
  });

  final VaultEntryDetails? existing;
  final String? initialPassword;
  final bool totpOnly;
  final bool titleUsernameOnly;

  @override
  State<_AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends State<_AddEntrySheet> {
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _username = TextEditingController(text: widget.existing?.username);
  late final _password = TextEditingController(
    text: widget.existing?.password ?? widget.initialPassword,
  );
  late final _url = TextEditingController(
    text: widget.existing?.url ?? 'https://',
  );
  late final _notes = TextEditingController(text: widget.existing?.notes);
  late final _totpSecret = TextEditingController(
    text: widget.existing?.totpSecret,
  );
  late String _category = widget.existing?.category ?? '';
  late bool _favourite = widget.existing?.favourite ?? false;
  String? _titleError;
  String? _totpError;

  @override
  void dispose() {
    _title.dispose();
    _username.dispose();
    _password.dispose();
    _url.dispose();
    _notes.dispose();
    _totpSecret.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final generated = await generatePassword(
      length: 16,
      lowercase: true,
      uppercase: true,
      numbers: true,
      symbols: true,
    );
    if (!mounted) return;
    setState(() => _password.text = generated);
  }

  String get _normalizedUrl {
    final url = _url.text.trim();
    if (url.isEmpty || url == 'https://') return '';
    if (url.contains('://')) return url;
    return 'https://$url';
  }

  Future<void> _scanQr() async {
    final scanned = await scanTotpQr(context);
    if (!mounted || scanned == null) return;
    setState(() {
      _totpSecret.text = scanned.secret;
      _totpError = null;
      if (_title.text.trim().isEmpty) _title.text = scanned.title;
      if (_username.text.trim().isEmpty) _username.text = scanned.username;
    });
  }

  void _save() {
    final secret = _totpSecret.text.replaceAll(RegExp(r'[\s-]'), '');
    setState(() {
      _titleError = _title.text.trim().isEmpty ? 'Title is required' : null;
      _totpError =
          secret.isNotEmpty && !RegExp(r'^[A-Za-z2-7]+=*$').hasMatch(secret)
          ? 'That does not look like a valid base32 secret'
          : null;
    });
    if (_titleError != null || _totpError != null) return;
    Navigator.pop(
      context,
      NewVaultEntry(
        title: _title.text,
        username: _username.text,
        password: _password.text,
        url: _normalizedUrl,
        notes: _notes.text,
        category: _category,
        favourite: _favourite,
        totpSecret: _totpSecret.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.existing != null
                      ? 'Edit entry'
                      : widget.totpOnly
                      ? 'Add code'
                      : 'Add entry',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Cancel',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(FluentIcons.dismiss_24_regular),
                style: IconButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.onSurface
                      .withValues(alpha: 0.08),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          AppTextField(
            controller: _title,
            label: 'Title',
            required: true,
            errorText: _titleError,
            onChanged: (_) {
              if (_titleError != null) setState(() => _titleError = null);
            },
            hintText: 'e.g. GitHub',
            autofocus: true,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _username,
            label: 'Username',
            hintText: 'Enter username or email',
          ),
          if (!widget.totpOnly && !widget.titleUsernameOnly) ...[
            const SizedBox(height: 12),
            AppTextField(
              controller: _password,
              label: 'Password',
              hintText: 'Enter password',
              obscureText: true,
              showVisibilityToggle: true,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: PasswordStrength(password: _password.text)),
                const SizedBox(width: 10),
                TextButton.icon(
                  onPressed: _generate,
                  icon: const Icon(FluentIcons.wand_24_regular, size: 18),
                  label: const Text('Generate'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _url,
              label: 'URL',
              hintText: 'https://example.com',
              keyboardType: TextInputType.url,
            ),
          ],
          if (!widget.titleUsernameOnly) ...[
            const SizedBox(height: 16),
            Text(
              'Category',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface
                    .withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SlidingPills(
                items: [
                  const SlidingPillItem(label: 'None'),
                  for (final category in vaultCategories)
                    SlidingPillItem(label: category),
                ],
                selectedIndex: _category.isEmpty
                    ? 0
                    : 1 + vaultCategories.indexOf(_category),
                onChanged: (index) => setState(
                  () =>
                      _category = index == 0 ? '' : vaultCategories[index - 1],
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                _favourite
                    ? FluentIcons.star_24_filled
                    : FluentIcons.star_24_regular,
                size: 20,
                color: _favourite
                    ? const Color(0xFFFF9F0A)
                    : Theme.of(context).colorScheme.onSurface
                          .withValues(alpha: 0.5),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text('Favourite', style: TextStyle(fontSize: 15)),
              ),
              CupertinoSwitch(
                value: _favourite,
                onChanged: (value) => setState(() => _favourite = value),
              ),
            ],
          ),
          if (!widget.titleUsernameOnly) ...[
            const SizedBox(height: 12),
            AppTextField(
              controller: _totpSecret,
              label: '2FA secret (TOTP)',
              errorText: _totpError,
              onChanged: (_) {
                if (_totpError != null) setState(() => _totpError = null);
              },
              hintText: 'Base32 secret from the site',
              prefixIcon: FluentIcons.shield_keyhole_24_regular,
              suffixIcon: FluentIcons.qr_code_24_regular,
              suffixTooltip: 'Scan QR code',
              onSuffixTap: _scanQr,
            ),
          ],
          if (!widget.totpOnly && !widget.titleUsernameOnly) ...[
            const SizedBox(height: 12),
            AppTextField(
              controller: _notes,
              label: 'Notes',
              hintText: 'Write notes here...',
              minLines: 5,
              maxLines: 8,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _save,
            child: Text(
              widget.existing == null ? 'Save entry' : 'Save changes',
            ),
          ),
        ],
      ),
    );
  }
}
