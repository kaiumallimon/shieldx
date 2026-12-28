import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:shieldx/core/widgets/app_search_field.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/widgets/app_top_bar.dart';
import 'package:shieldx/core/widgets/sliding_pills.dart';
import 'package:shieldx/features/totp/presentation/widgets/totp_code_view.dart';
import 'package:shieldx/core/widgets/modal_sheet.dart';
import 'package:shieldx/features/vault/domain/entities/vault_entry.dart';
import 'package:shieldx/features/vault/domain/repositories/vault_repository.dart';
import 'package:shieldx/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:shieldx/features/vault/presentation/widgets/add_entry_sheet.dart';

class TotpPage extends StatefulWidget {
  const TotpPage({super.key});

  @override
  State<TotpPage> createState() => _TotpPageState();
}

class _TotpPageState extends State<TotpPage> {
  String _query = '';
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VaultBloc, VaultState>(
      builder: (context, state) {
        final theme = Theme.of(context);
        final entries = state is VaultUnlocked
            ? state.entries.where((entry) => entry.hasTotp).toList()
            : const <VaultEntrySummary>[];
        final query = _query.trim().toLowerCase();
        final filtered = entries.where((entry) {
          final matchesFilter = switch (_filter) {
            '' => true,
            'favourites' => entry.favourite,
            _ => entry.category == _filter,
          };
          final matchesQuery =
              query.isEmpty ||
              entry.title.toLowerCase().contains(query) ||
              entry.username.toLowerCase().contains(query) ||
              entry.category.toLowerCase().contains(query);
          return matchesFilter && matchesQuery;
        }).toList();
        final usedCategories = vaultCategories
            .where((c) => entries.any((e) => e.category == c))
            .toList();

        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppTopBar(
            title: 'Authenticator',
            actions: [
              AppTopBarAction(
                icon: FluentIcons.add_24_regular,
                tooltip: 'Add code',
                onPressed: () => showAddEntrySheet(context, totpOnly: true),
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      MediaQuery.paddingOf(context).top + 66,
                      16,
                      0,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: entries.isEmpty
                          ? SizedBox(
                              height:
                                  MediaQuery.sizeOf(context).height -
                                  MediaQuery.paddingOf(context).top -
                                  66 -
                                  120,
                              child: Center(child: _emptyState(context)),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AppSearchField(
                                  hintText: 'Search codes',
                                  onChanged: (value) =>
                                      setState(() => _query = value),
                                ),
                                const SizedBox(height: 14),
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: SlidingPills(
                                    items: [
                                      const SlidingPillItem(label: 'All'),
                                      const SlidingPillItem(
                                        label: 'Favourites',
                                        icon: Icon(
                                          FluentIcons.star_24_filled,
                                          size: 14,
                                          color: Color(0xFFFF9F0A),
                                        ),
                                      ),
                                      for (final category in usedCategories)
                                        SlidingPillItem(label: category),
                                    ],
                                    selectedIndex: switch (_filter) {
                                      '' => 0,
                                      'favourites' => 1,
                                      _ =>
                                        2 + usedCategories.indexOf(_filter),
                                    },
                                    onChanged: (index) => setState(
                                      () => _filter = switch (index) {
                                        0 => '',
                                        1 => 'favourites',
                                        _ => usedCategories[index - 2],
                                      },
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                if (filtered.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 40),
                                    child: Text(
                                      'No codes match.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: theme.colorScheme.onSurface
                                            .withValues(alpha: 0.55),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ),
                  if (entries.isNotEmpty && filtered.isNotEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
                      sliver: SliverList.builder(
                        itemCount: filtered.length,
                        itemBuilder: (context, i) {
                          final radius = BorderRadius.vertical(
                            top: i == 0
                                ? const Radius.circular(26)
                                : Radius.zero,
                            bottom: i == filtered.length - 1
                                ? const Radius.circular(26)
                                : Radius.zero,
                          );
                          return Container(
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surface,
                              borderRadius: radius,
                            ),
                            child: ClipRRect(
                              borderRadius: radius,
                              child: Column(
                                children: [
                                  if (i > 0)
                                    Divider(
                                      height: 1,
                                      thickness: 1,
                                      indent: 18,
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.08),
                                    ),
                                  RepaintBoundary(
                                    child: _dismissibleRow(
                                      context,
                                      filtered[i],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    )
                  else
                    const SliverToBoxAdapter(
                      child: SizedBox(height: 120),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _dismissibleRow(BuildContext context, VaultEntrySummary entry) {
    return Dismissible(
      key: ValueKey(entry.id),
      background: Container(
        color: const Color(0xFF007AFF),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 22),
        child: const Icon(
          FluentIcons.edit_24_regular,
          color: Colors.white,
          size: 24,
        ),
      ),
      secondaryBackground: Container(
        color: const Color(0xFFFF3B30),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        child: const Icon(
          FluentIcons.delete_24_regular,
          color: Colors.white,
          size: 24,
        ),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          final details = await context.read<VaultRepository>().getEntry(
            entry.id,
          );
          if (context.mounted) {
            await showEditEntrySheet(context, details, titleUsernameOnly: true);
          }
          return false;
        }
        return _confirmDelete(context, entry);
      },
      onDismissed: (_) {
        context.read<VaultBloc>().add(VaultEntryDeleted(entry.id));
      },
      child: _row(context, entry),
    );
  }

  Future<bool> _confirmDelete(
    BuildContext context,
    VaultEntrySummary entry,
  ) async {
    final result = await showModalSheet<bool>(
      context: context,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Delete ${entry.title}?',
              style: Theme.of(sheetContext).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'This removes the entry and its one-time code from your vault.',
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: Theme.of(sheetContext).colorScheme.onSurface
                    .withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.pop(sheetContext, true),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFD70015),
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(sheetContext, false),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
    return result ?? false;
  }

  Widget _row(BuildContext context, VaultEntrySummary entry) {
    final theme = Theme.of(context);
    final label = entry.username.trim().isEmpty
        ? entry.title
        : '${entry.title}: ${entry.username}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ),
              if (entry.favourite) ...[
                const SizedBox(width: 6),
                const Icon(
                  FluentIcons.star_24_filled,
                  size: 16,
                  color: Color(0xFFFF9F0A),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          TotpCodeView(entryId: entry.id, fontSize: 34, expanded: true),
        ],
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: const Color(0xFF007AFF).withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            FluentIcons.shield_keyhole_24_regular,
            size: 32,
            color: Color(0xFF007AFF),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'No authenticator codes',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Add a 2FA secret to an entry and its one-time code will show up here.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            height: 1.4,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () => showAddEntrySheet(context, totpOnly: true),
          icon: const Icon(FluentIcons.add_20_regular, size: 18),
          label: const Text('Add code'),
        ),
      ],
    );
  }
}
