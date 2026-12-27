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
      color: AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppTheme.border),
      ),
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: Color(0xFF1C2A20),
          child: Icon(Icons.key_outlined, color: AppTheme.seed),
        ),
        title: Text(entry.title),
        subtitle: entry.username.isEmpty ? null : Text(entry.username),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
