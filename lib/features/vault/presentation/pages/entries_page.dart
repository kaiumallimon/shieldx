import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:shieldx/features/vault/presentation/widgets/add_entry_dialog.dart';
import 'package:shieldx/features/vault/presentation/widgets/entry_details_dialog.dart';
import 'package:shieldx/features/vault/presentation/widgets/entry_tile.dart';

class EntriesPage extends StatelessWidget {
  const EntriesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<VaultBloc, VaultState>(
      listenWhen: (previous, current) =>
          (previous is VaultUnlocked && current is VaultLocked) ||
          (current is VaultUnlocked && current.selectedEntry != null),
      listener: (context, state) {
        if (state is VaultLocked) {
          Navigator.of(context).pop();
          return;
        }
        if (state is VaultUnlocked && state.selectedEntry != null) {
          showEntryDetailsDialog(context, state.selectedEntry!);
        }
      },
      builder: (context, state) {
        final entries = state is VaultUnlocked ? state.entries : const [];
        return Scaffold(
          appBar: AppBar(
            title: const Text('ShieldX'),
            actions: [
              IconButton(
                tooltip: 'Lock vault',
                onPressed: () =>
                    context.read<VaultBloc>().add(const VaultLockRequested()),
                icon: const Icon(Icons.lock_outline),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showAddEntryDialog(context),
            icon: const Icon(Icons.add),
            label: const Text('Add entry'),
          ),
          body: entries.isEmpty
              ? Center(
                  child: Text(
                    'Your vault is empty.\nAdd your first entry.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade400, height: 1.5),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => EntryTile(
                    entry: entries[index],
                    onTap: () => context.read<VaultBloc>().add(
                      VaultEntryOpened(entries[index].id),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
