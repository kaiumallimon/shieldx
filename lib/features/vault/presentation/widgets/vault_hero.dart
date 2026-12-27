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
    const blue = Color(0xFF0A84FF);
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B2A52), Color(0xFF071426), Color(0xFF04090F)],
          stops: [0, 0.55, 1],
        ),
        borderRadius: BorderRadius.circular(32),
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
                      color: blue.withValues(alpha: 0.16),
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
                  color: blue.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                  border: Border.all(color: blue.withValues(alpha: 0.35)),
                ),
                child: const Icon(
                  FluentIcons.shield_24_filled,
                  size: 26,
                  color: Color(0xFF64B5FF),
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
                      color: Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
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
                          'Vault unlocked · on this device only',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.85),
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
                          ?.copyWith(
                            color: Colors.white,
                            height: 1.12,
                            fontSize: 32,
                          ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Encrypted with Argon2id and XChaCha20.\nNo accounts. No cloud. No tracking.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: Colors.white.withValues(alpha: 0.62),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _HeroStat(
                            value: '$entryCount',
                            label: entryCount == 1 ? 'entry' : 'entries',
                          ),
                        ),
                        const _HeroDivider(),
                        const Expanded(
                          child: _HeroStat(value: 'Local', label: 'storage'),
                        ),
                        const _HeroDivider(),
                        const Expanded(
                          child: _HeroStat(
                            value: '256-bit',
                            label: 'vault key',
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
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF071426),
                      ),
                      icon: const Icon(FluentIcons.add_24_regular, size: 18),
                      label: const Text('Add entry'),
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
  const _HeroDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 34,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      color: Colors.white.withValues(alpha: 0.10),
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
            fontSize: 16,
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
