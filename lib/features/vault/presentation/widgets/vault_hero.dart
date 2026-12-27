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
    const green = Color(0xFF22C55E);
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0B1F14),
        borderRadius: BorderRadius.circular(28),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            Positioned(
              right: -28,
              top: -28,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  color: green.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  FluentIcons.shield_24_regular,
                  size: 56,
                  color: green,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 240,
                    child: Text(
                      'Your passwords, only yours.',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(color: Colors.white, height: 1.15),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Stored locally. Encrypted with Argon2id.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.65),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      _HeroStat(
                        value: '$entryCount',
                        label: entryCount == 1 ? 'entry' : 'entries',
                      ),
                      const SizedBox(width: 28),
                      const _HeroStat(value: 'Local', label: 'only'),
                      const SizedBox(width: 28),
                      const _HeroStat(value: 'XChaCha20', label: 'encryption'),
                    ],
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: onAddEntry,
                    style: FilledButton.styleFrom(
                      backgroundColor: green,
                      foregroundColor: const Color(0xFF06240F),
                    ),
                    icon: const Icon(FluentIcons.add_24_regular, size: 18),
                    label: const Text('Add entry'),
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

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.white.withValues(alpha: 0.55),
          ),
        ),
      ],
    );
  }
}
