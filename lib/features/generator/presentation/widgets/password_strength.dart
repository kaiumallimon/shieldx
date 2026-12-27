import 'package:material_ui/material_ui.dart';

/// Rough strength estimate from length and character variety.
class PasswordStrength extends StatelessWidget {
  const PasswordStrength({super.key, required this.password});

  final String password;

  int get _score {
    if (password.isEmpty) return 0;
    var variety = 0;
    if (password.contains(RegExp(r'[a-z]'))) variety++;
    if (password.contains(RegExp(r'[A-Z]'))) variety++;
    if (password.contains(RegExp(r'[0-9]'))) variety++;
    if (password.contains(RegExp(r'[^A-Za-z0-9]'))) variety++;
    final length = password.length;
    if (length >= 16 && variety >= 3) return 4;
    if (length >= 12 && variety >= 3) return 3;
    if (length >= 8 && variety >= 2) return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final score = _score;
    final (label, color) = switch (score) {
      4 => ('Excellent', const Color(0xFF1F8A3D)),
      3 => ('Strong', const Color(0xFF0077B6)),
      2 => ('Fair', const Color(0xFFE86A00)),
      1 => ('Weak', const Color(0xFFD70015)),
      _ => ('', Colors.transparent),
    };
    return Row(
      children: [
        for (var i = 0; i < 4; i++) ...[
          Expanded(
            child: Container(
              height: 4,
              decoration: BoxDecoration(
                color: i < score
                    ? color
                    : Theme.of(context).colorScheme.onSurface
                          .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          if (i < 3) const SizedBox(width: 6),
        ],
        const SizedBox(width: 10),
        SizedBox(
          width: 64,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
