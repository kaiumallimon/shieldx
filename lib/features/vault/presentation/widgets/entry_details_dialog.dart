import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/features/vault/domain/entities/vault_entry.dart';
import 'package:shieldx/features/vault/presentation/bloc/vault_bloc.dart';

Future<void> showEntryDetailsDialog(
  BuildContext context,
  VaultEntryDetails entry,
) async {
  final bloc = context.read<VaultBloc>();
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
                  onPressed: () => setDialogState(() => visible = !visible),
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
            onPressed: () {
              bloc.add(VaultEntryDeleted(entry.id));
              Navigator.pop(context);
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

  bloc.add(const VaultEntryClosed());
}
