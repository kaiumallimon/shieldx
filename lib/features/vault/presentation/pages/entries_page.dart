import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shieldx/core/router/app_router.dart';
import 'package:shieldx/core/widgets/app_top_bar.dart';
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
          context.go(AppRoutes.gate);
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
          extendBodyBehindAppBar: true,
          appBar: AppTopBar(
            title: 'ShieldX',
            actions: [
              AppTopBarAction(
                icon: FluentIcons.lock_closed_24_regular,
                tooltip: 'Lock vault',
                onPressed: () =>
                    context.read<VaultBloc>().add(const VaultLockRequested()),
              ),
            ],
          ),
          floatingActionButton: Padding(
            padding: const EdgeInsets.only(bottom: 84),
            child: FloatingActionButton.extended(
              onPressed: () => showAddEntrySheet(context),
              icon: const Icon(FluentIcons.add_24_regular),
              label: const Text('Add entry'),
            ),
          ),
          body: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 66, 16, 120),
                  children: [
                    Text(
                      'Your vault',
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      allEntries.length == 1
                          ? '1 entry · Locked with Argon2id'
                          : '${allEntries.length} entries · Locked with Argon2id',
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurface
                            .withValues(alpha: 0.55),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      onChanged: (value) => setState(() => _query = value),
                      style: const TextStyle(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Search entries',
                        prefixIcon: const Icon(
                          FluentIcons.search_24_regular,
                          size: 20,
                        ),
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
                    const SizedBox(height: 24),
                    if (entries.isEmpty)
                      _emptyState(context, allEntries.isEmpty)
                    else ...[
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 8),
                        child: Text(
                          query.isEmpty ? 'ALL ENTRIES' : 'RESULTS',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.6,
                            color: Theme.of(context).colorScheme.onSurface
                                .withValues(alpha: 0.45),
                          ),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(26),
                          child: Column(
                            children: [
                              for (var i = 0; i < entries.length; i++) ...[
                                if (i > 0)
                                  Divider(
                                    height: 1,
                                    thickness: 1,
                                    indent: 64,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.08),
                                  ),
                                EntryTile(
                                  entry: entries[i],
                                  onTap: () => context.read<VaultBloc>().add(
                                    VaultEntryOpened(entries[i].id),
                                  ),
                                ),
                              ],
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
        );
      },
    );
  }

  Widget _emptyState(BuildContext context, bool vaultEmpty) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 64),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              FluentIcons.shield_24_regular,
              size: 32,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            vaultEmpty ? 'Your vault is empty' : 'No matches',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            vaultEmpty
                ? 'Add your first entry to get started.'
                : 'No entries match your search.',
            style: TextStyle(
              fontSize: 13,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          if (vaultEmpty) ...[
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => showAddEntrySheet(context),
              child: const Text('Add entry'),
            ),
          ],
        ],
      ),
    );
  }
}
