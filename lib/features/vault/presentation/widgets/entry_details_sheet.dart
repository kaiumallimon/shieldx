import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/widgets/modal_sheet.dart';
import 'package:shieldx/features/vault/domain/entities/vault_entry.dart';
import 'package:shieldx/features/vault/presentation/bloc/vault_bloc.dart';

Future<void> showEntryDetailsSheet(
  BuildContext context,
  VaultEntryDetails entry,
) async {
  final bloc = context.read<VaultBloc>();

  await showModalSheet<void>(
    context: context,
    builder: (_) => _EntryDetailsSheet(entry: entry, bloc: bloc),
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

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;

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
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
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
                tooltip: _visible ? 'Hide password' : 'Show password',
                onPressed: () => setState(() => _visible = !_visible),
                icon: Icon(
                  _visible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
            ],
          ),
          if (entry.url.isNotEmpty) ...[
            const SizedBox(height: 14),
            _DetailRow(label: 'URL', value: entry.url),
          ],
          if (entry.notes.isNotEmpty) ...[
            const SizedBox(height: 14),
            _DetailRow(label: 'Notes', value: entry.notes),
          ],
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () {
              widget.bloc.add(VaultEntryDeleted(entry.id));
              Navigator.pop(context);
            },
            icon: const Icon(Icons.delete_outline),
            label: const Text('Delete entry'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red.shade300,
              side: BorderSide(
                color: Colors.red.shade300.withValues(alpha: 0.5),
              ),
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ],
      ),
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
            color: Colors.grey.shade400,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 4),
        SelectableText(
          value,
          style: TextStyle(
            fontSize: 16,
            fontFamily: monospace ? 'monospace' : null,
          ),
        ),
      ],
    );
  }
}
