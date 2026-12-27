import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:material_ui/material_ui.dart';

class VaultHero extends StatelessWidget {
  const VaultHero({
    super.key,
    required this.entryCount,
    required this.onAddEntry,
  });

  final int entryCount;
  final VoidCallback onAddEntry;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const blue = Color(0xFF0A84FF);

    // Light theme: airy pale-blue card. Dark theme: deep navy, darker
    // than the page around it.
    final gradient = isDark
        ? const [Color(0xFF0A1E3C), Color(0xFF050D1A), Color(0xFF02060D)]
        : const [Color(0xFFE8F2FF), Color(0xFFD9EAFF), Color(0xFFF4F8FF)];
    final fg = isDark ? Colors.white : const Color(0xFF0B1F3A);
    final fgMuted = fg.withValues(alpha: isDark ? 0.62 : 0.58);
    final panel = isDark
        ? Colors.white.withValues(alpha: 0.07)
        : Colors.white.withValues(alpha: 0.55);
    final panelBorder = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : blue.withValues(alpha: 0.14);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradient,
          stops: const [0, 0.55, 1],
        ),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: panelBorder),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: Stack(
          children: [
            // Concentric rings radiating from the shield, top right.
            for (final size in [320.0, 240.0, 170.0])
              Positioned(
                right: -size / 2 + 44,
                top: -size / 2 + 44,
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: blue.withValues(alpha: isDark ? 0.16 : 0.22),
                      width: 1,
                    ),
                  ),
                ),
              ),
            Positioned(
              right: 18,
              top: 18,
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: isDark ? blue.withValues(alpha: 0.18) : blue,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: blue.withValues(alpha: isDark ? 0.35 : 0),
                  ),
                ),
                child: Icon(
                  FluentIcons.shield_24_filled,
                  size: 26,
                  color: isDark ? const Color(0xFF64B5FF) : Colors.white,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: panel,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: panelBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: Color(0xFF30D158),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          'Vault unlocked \u00b7 on this device only',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: fg.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: 260,
                    child: Text(
                      'Your passwords,\nonly yours.',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(color: fg, height: 1.12, fontSize: 32),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Encrypted with Argon2id and XChaCha20.\nNo accounts. No cloud. No tracking.',
                    style: TextStyle(fontSize: 13, height: 1.5, color: fgMuted),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: panel,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: panelBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _HeroStat(
                            value: '$entryCount',
                            label: entryCount == 1 ? 'entry' : 'entries',
                            fg: fg,
                          ),
                        ),
                        _HeroDivider(color: panelBorder),
                        Expanded(
                          child: _HeroStat(
                            value: 'Local',
                            label: 'storage',
                            fg: fg,
                          ),
                        ),
                        _HeroDivider(color: panelBorder),
                        Expanded(
                          child: _HeroStat(
                            value: '256-bit',
                            label: 'vault key',
                            fg: fg,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onAddEntry,
                      style: FilledButton.styleFrom(
                        backgroundColor: isDark ? Colors.white : blue,
                        foregroundColor: isDark
                            ? const Color(0xFF050D1A)
                            : Colors.white,
                      ),
                      icon: const Icon(FluentIcons.add_24_regular, size: 18),
                      label: const Text('Add password'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroDivider extends StatelessWidget {
  const _HeroDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 34,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      color: color,
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.value, required this.label, required this.fg});

  final String value;
  final String label;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: fg.withValues(alpha: 0.55)),
        ),
      ],
    );
  }
}
