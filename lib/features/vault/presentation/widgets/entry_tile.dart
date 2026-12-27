import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/widgets/entry_icon.dart';
import 'package:shieldx/features/vault/domain/entities/vault_entry.dart';

/// One row inside the iOS-style grouped entry card.
class EntryTile extends StatelessWidget {
  const EntryTile({
    super.key,
    required this.entry,
    required this.onTap,
    this.isFirst = false,
    this.isLast = false,
  });

  final VaultEntrySummary entry;
  final VoidCallback onTap;
  final bool isFirst;
  final bool isLast;

  static const _tints = [
    Color(0xFF22C55E),
    Color(0xFF0A84FF),
    Color(0xFFBF5AF2),
    Color(0xFFFF9F0A),
    Color(0xFFFF375F),
    Color(0xFF64D2FF),
    Color(0xFFFFD60A),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = entry.title.trim();
    final initial = title.isEmpty ? '?' : title.characters.first.toUpperCase();
    final tint = _tints[title.hashCode.abs() % _tints.length];

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.vertical(
          top: isFirst ? const Radius.circular(26) : Radius.zero,
          bottom: isLast ? const Radius.circular(26) : Radius.zero,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              EntryIcon(
                url: entry.url,
                fallback: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Text(
                      initial,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: tint,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (entry.username.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(
                        entry.username,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.55,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (entry.favourite) ...[
                const Icon(
                  FluentIcons.star_24_filled,
                  size: 16,
                  color: Color(0xFFFF9F0A),
                ),
                const SizedBox(width: 6),
              ],
              Icon(
                FluentIcons.chevron_right_24_regular,
                size: 16,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
