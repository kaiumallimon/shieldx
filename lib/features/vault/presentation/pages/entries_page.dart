import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:shieldx/features/vault/presentation/widgets/add_entry_sheet.dart';
import 'package:shieldx/features/vault/presentation/widgets/entry_details_sheet.dart';
import 'package:shieldx/features/vault/presentation/widgets/entry_tile.dart';

class EntriesPage extends StatefulWidget {
  const EntriesPage({super.key});

  @override
  State<EntriesPage> createState() => _EntriesPageState();
}

class _EntriesPageState extends State<EntriesPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<VaultBloc, VaultState>(
      listenWhen: (previous, current) =>
          (previous is VaultUnlocked && current is VaultLocked) ||
          (current is VaultUnlocked &&
              current.selectedEntry != null &&
              (previous is! VaultUnlocked ||
                  previous.selectedEntry?.id != current.selectedEntry!.id)),
      listener: (context, state) {
        if (state is VaultLocked) {
          Navigator.of(context).pop();
          return;
        }
        if (state is VaultUnlocked && state.selectedEntry != null) {
          showEntryDetailsSheet(context, state.selectedEntry!);
        }
      },
      builder: (context, state) {
        final allEntries = state is VaultUnlocked ? state.entries : const [];
        final query = _query.trim().toLowerCase();
        final entries = query.isEmpty
            ? allEntries
            : allEntries
                  .where(
                    (entry) =>
                        entry.title.toLowerCase().contains(query) ||
                        entry.username.toLowerCase().contains(query) ||
                        entry.url.toLowerCase().contains(query),
                  )
                  .toList();
        final isDark = Theme.of(context).brightness == Brightness.dark;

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
            onPressed: () => showAddEntrySheet(context),
            icon: const Icon(Icons.add),
            label: const Text('Add entry'),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  onChanged: (value) => setState(() => _query = value),
                  style: const TextStyle(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Search entries',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    filled: true,
                    fillColor: const Color(0xFF767680)
                        .withValues(alpha: isDark ? 0.24 : 0.12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: entries.isEmpty
                    ? Center(
                        child: Text(
                          allEntries.isEmpty
                              ? 'Your vault is empty.\nAdd your first entry.'
                              : 'No entries match your search.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey.shade400,
                            height: 1.5,
                          ),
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
              ),
            ],
          ),
        );
      },
    );
  }
}
