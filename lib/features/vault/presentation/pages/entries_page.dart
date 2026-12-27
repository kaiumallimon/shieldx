import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shieldx/core/router/app_router.dart';
import 'package:shieldx/core/widgets/app_top_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/features/vault/domain/entities/vault_entry.dart';
import 'package:shieldx/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:shieldx/features/vault/presentation/widgets/add_entry_sheet.dart';
import 'package:shieldx/features/vault/presentation/widgets/entry_details_sheet.dart';
import 'package:shieldx/features/vault/presentation/widgets/entry_tile.dart';
import 'package:shieldx/features/vault/presentation/widgets/vault_hero.dart';

class EntriesPage extends StatefulWidget {
  const EntriesPage({super.key});

  @override
  State<EntriesPage> createState() => _EntriesPageState();
}

class _EntriesPageState extends State<EntriesPage> {
  String _query = '';
  String _filter = ''; // '' = all, 'favourites', or a category name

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
        final entries = allEntries.where((entry) {
          final matchesFilter = switch (_filter) {
            '' => true,
            'favourites' => entry.favourite,
            _ => entry.category == _filter,
          };
          final matchesQuery =
              query.isEmpty ||
              entry.title.toLowerCase().contains(query) ||
              entry.username.toLowerCase().contains(query) ||
              entry.url.toLowerCase().contains(query) ||
              entry.category.toLowerCase().contains(query);
          return matchesFilter && matchesQuery;
        }).toList();
        final usedCategories = vaultCategories
            .where((c) => allEntries.any((e) => e.category == c))
            .toList();
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppTopBar(
            title: 'Your vault',
            actions: [
              AppTopBarAction(
                icon: FluentIcons.lock_closed_24_regular,
                tooltip: 'Lock vault',
                onPressed: () =>
                    context.read<VaultBloc>().add(const VaultLockRequested()),
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  MediaQuery.paddingOf(context).top + 66,
                  16,
                  120,
                ),
                children: [
                  VaultHero(
                    entryCount: allEntries.length,
                    onAddEntry: () => showAddEntrySheet(context),
                  ),
                  const SizedBox(height: 20),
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
                  if (allEntries.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: const Text('All'),
                            selected: _filter.isEmpty,
                            onSelected: (_) => setState(() => _filter = ''),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            avatar: Icon(
                              FluentIcons.star_24_filled,
                              size: 14,
                              color: _filter == 'favourites'
                                  ? Theme.of(context).colorScheme.onPrimary
                                  : const Color(0xFFFF9F0A),
                            ),
                            label: const Text('Favourites'),
                            selected: _filter == 'favourites',
                            onSelected: (_) =>
                                setState(() => _filter = 'favourites'),
                          ),
                          for (final category in usedCategories) ...[
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: Text(category),
                              selected: _filter == category,
                              onSelected: (_) =>
                                  setState(() => _filter = category),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (entries.isEmpty)
                    _emptyState(context, allEntries.isEmpty)
                  else ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 8),
                      child: Text(
                        query.isNotEmpty
                            ? 'RESULTS'
                            : switch (_filter) {
                                '' => 'ALL ENTRIES',
                                'favourites' => 'FAVOURITES',
                                _ => _filter.toUpperCase(),
                              },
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
                                  color: Theme.of(context).colorScheme.onSurface
                                      .withValues(alpha: 0.08),
                                ),
                              EntryTile(
                                entry: entries[i],
                                isFirst: i == 0,
                                isLast: i == entries.length - 1,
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
