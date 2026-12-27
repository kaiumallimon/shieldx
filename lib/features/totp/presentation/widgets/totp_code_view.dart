import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:shieldx/src/rust/api/vault_api.dart' as rust;

/// Live TOTP code for one entry: grouped digits, countdown, tap to copy.
/// The secret never leaves Rust; only the current code is fetched.
class TotpCodeView extends StatefulWidget {
  const TotpCodeView({
    super.key,
    required this.entryId,
    this.fontSize = 28,
    this.expanded = false,
  });

  final String entryId;
  final double fontSize;

  /// Code left, countdown pushed to the far right.
  final bool expanded;

  @override
  State<TotpCodeView> createState() => _TotpCodeViewState();
}

class _TotpCodeViewState extends State<TotpCodeView> {
  Timer? _timer;
  Timer? _clipboardTimer;
  rust.TotpCode? _totp;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clipboardTimer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final totp = await rust.totpCode(id: widget.entryId);
      if (mounted) setState(() => _totp = totp);
    } catch (_) {
      // Vault locked or secret removed; keep the last shown code.
    }
  }

  Future<void> _copy() async {
    final code = _totp?.code;
    if (code == null) return;
    final clearSeconds = context.read<SettingsCubit>().state.clipboardSeconds;
    await Clipboard.setData(ClipboardData(text: code));
    _clipboardTimer?.cancel();
    _clipboardTimer = Timer(Duration(seconds: clearSeconds), () async {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (data?.text == code) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Code copied. Clipboard clears in $clearSeconds seconds.',
        ),
      ),
    );
  }

  String get _grouped {
    final code = _totp?.code ?? '------';
    return code.length == 6
        ? '${code.substring(0, 3)} ${code.substring(3)}'
        : code;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final remaining = _totp?.secondsRemaining ?? 30;
    final expiring = remaining <= 5;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _copy,
      child: Row(
        mainAxisSize: widget.expanded ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Text(
            _grouped,
            style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontSize: widget.fontSize,
              fontWeight: FontWeight.w600,
              letterSpacing: 2,
              color: expiring ? const Color(0xFFFF453A) : null,
            ),
          ),
          if (widget.expanded) const Spacer() else const SizedBox(width: 12),
          SizedBox(
            width: 24,
            height: 24,
            child: CustomPaint(
              painter: _CountdownPainter(
                fraction: remaining / 30,
                color: expiring
                    ? const Color(0xFFFF453A)
                    : CupertinoColors.activeBlue,
                trackColor: theme.colorScheme.onSurface.withValues(alpha: 0.12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Google Authenticator style pie countdown: a filled wedge that
/// drains as the 30 second window runs out. No seconds shown.
class _CountdownPainter extends CustomPainter {
  const _CountdownPainter({
    required this.fraction,
    required this.color,
    required this.trackColor,
  });

  final double fraction;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    canvas.drawCircle(center, radius, Paint()..color = trackColor);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      fraction.clamp(0.0, 1.0) * 2 * math.pi,
      true,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_CountdownPainter old) =>
      old.fraction != fraction ||
      old.color != color ||
      old.trackColor != trackColor;
}
