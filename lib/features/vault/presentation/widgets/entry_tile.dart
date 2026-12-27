import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/theme/app_theme.dart';
import 'package:shieldx/features/vault/domain/entities/vault_entry.dart';

class EntryTile extends StatelessWidget {
  const EntryTile({super.key, required this.entry, required this.onTap});

  final VaultEntrySummary entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppTheme.seed.withValues(alpha: 0.14),
          child: const Icon(FluentIcons.key_24_regular, color: AppTheme.seed),
        ),
        title: Text(entry.title),
        subtitle: entry.username.isEmpty ? null : Text(entry.username),
        trailing: const Icon(FluentIcons.chevron_right_24_regular),
        onTap: onTap,
      ),
    );
  }
}
