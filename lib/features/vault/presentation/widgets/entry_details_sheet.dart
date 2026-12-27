import 'package:fluentui_system_icons/fluentui_system_icons.dart';

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/widgets/modal_sheet.dart';
import 'package:shieldx/features/vault/domain/entities/vault_entry.dart';
import 'package:shieldx/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:shieldx/features/vault/presentation/widgets/add_entry_sheet.dart';
import 'package:shieldx/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:shieldx/features/totp/presentation/widgets/totp_code_view.dart';

Future<void> showEntryDetailsSheet(
  BuildContext context,
  VaultEntryDetails entry,
) async {
  final bloc = context.read<VaultBloc>();

  await showModalSheet<void>(
    context: context,
    builder: (_) => BlocProvider.value(
      value: bloc,
      child: _EntryDetailsSheet(entry: entry, bloc: bloc),
    ),
  );

  bloc.add(const VaultEntryClosed());
}

class _EntryDetailsSheet extends StatefulWidget {
  const _EntryDetailsSheet({required this.entry, required this.bloc});

  final VaultEntryDetails entry;
  final VaultBloc bloc;

  @override
  State<_EntryDetailsSheet> createState() => _EntryDetailsSheetState();
}

class _EntryDetailsSheetState extends State<_EntryDetailsSheet> {
  bool _visible = false;
  Timer? _clipboardTimer;

  @override
  void dispose() {
    _clipboardTimer?.cancel();
    super.dispose();
  }

  Future<void> _copyPassword(String password) async {
    final clearSeconds = context.read<SettingsCubit>().state.clipboardSeconds;
    await Clipboard.setData(ClipboardData(text: password));
    _clipboardTimer?.cancel();
    _clipboardTimer = Timer(Duration(seconds: clearSeconds), () async {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (data?.text == password) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Password copied. Clipboard clears in '
          '$clearSeconds seconds.',
        ),
      ),
    );
  }

  Future<void> _confirmDelete(VaultEntryDetails entry) async {
    final confirmed = await showModalSheet<bool>(
      context: context,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Delete entry?',
              style: Theme.of(sheetContext).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Text(
              '"${entry.title}" will be permanently deleted from your vault.',
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.pop(sheetContext, true),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.pop(sheetContext, false),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && mounted) {
      widget.bloc.add(VaultEntryDeleted(entry.id));
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VaultBloc, VaultState>(
      bloc: widget.bloc,
      builder: (context, state) {
        final entry =
            (state is VaultUnlocked &&
                state.selectedEntry?.id == widget.entry.id)
            ? state.selectedEntry!
            : widget.entry;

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
                      entry.title,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    tooltip: entry.favourite
                        ? 'Remove from favourites'
                        : 'Add to favourites',
                    onPressed: () => widget.bloc.add(
                      VaultFavouriteToggled(entry.id, !entry.favourite),
                    ),
                    icon: Icon(
                      entry.favourite
                          ? FluentIcons.star_24_filled
                          : FluentIcons.star_24_regular,
                      color: entry.favourite ? const Color(0xFFFF9F0A) : null,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.onSurface
                          .withValues(alpha: 0.08),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Edit entry',
                    onPressed: () => showEditEntrySheet(context, entry),
                    icon: const Icon(FluentIcons.edit_24_regular),
                    style: IconButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.onSurface
                          .withValues(alpha: 0.08),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Close',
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
              if (entry.username.isNotEmpty) ...[
                _DetailRow(label: 'Username', value: entry.username),
                const SizedBox(height: 14),
              ],
              Row(
                children: [
                  Expanded(
                    child: _DetailRow(
                      label: 'Password',
                      value: _visible ? entry.password : '••••••••••',
                      monospace: true,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy password',
                    onPressed: () => _copyPassword(entry.password),
                    icon: const Icon(FluentIcons.copy_24_regular),
                  ),
                  IconButton(
                    tooltip: _visible ? 'Hide password' : 'Show password',
                    onPressed: () => setState(() => _visible = !_visible),
                    icon: Icon(
                      _visible
                          ? FluentIcons.eye_off_24_regular
                          : FluentIcons.eye_24_regular,
                    ),
                  ),
                ],
              ),
              if (entry.url.isNotEmpty) ...[
                const SizedBox(height: 14),
                _DetailRow(label: 'URL', value: entry.url),
              ],
              if (entry.category.isNotEmpty) ...[
                const SizedBox(height: 14),
                _DetailRow(label: 'Category', value: entry.category),
              ],
              if (entry.totpSecret.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  'ONE-TIME CODE',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface
                        .withValues(alpha: 0.55),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TotpCodeView(entryId: entry.id),
                ),
              ],
              if (entry.notes.isNotEmpty) ...[
                const SizedBox(height: 14),
                _DetailRow(label: 'Notes', value: entry.notes),
              ],
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () => _confirmDelete(entry),
                icon: const Icon(FluentIcons.delete_24_regular),
                label: const Text('Delete entry'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade600,
                  side: BorderSide(
                    color: Colors.red.shade600.withValues(alpha: 0.5),
                  ),
                  minimumSize: const Size.fromHeight(50),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.monospace = false,
  });

  final String label;
  final String value;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface
                .withValues(alpha: 0.55),
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 4),
        SelectableText(
          value,
          style: TextStyle(
            fontSize: 14,
            fontFamily: monospace ? 'JetBrainsMono' : null,
          ),
        ),
      ],
    );
  }
}
