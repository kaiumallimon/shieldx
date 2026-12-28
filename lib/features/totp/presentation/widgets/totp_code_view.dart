import 'dart:async';

import 'package:shieldx/core/widgets/app_snack_bar.dart';

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:shieldx/src/rust/api/vault_api.dart' as rust;

/// One shared 1 second ticker for every TOTP row, instead of a timer
/// per row. Refcounted: starts with the first row, stops with the last.
class TotpTicker {
  TotpTicker._();

  static final ValueNotifier<int> seconds = ValueNotifier<int>(_remaining());
  static Timer? _timer;
  static Timer? _alignTimer;
  static int _refs = 0;

  static int _remaining() =>
      30 - (DateTime.now().millisecondsSinceEpoch ~/ 1000) % 30;

  static void acquire() {
    _refs++;
    if (_timer != null) return;
    seconds.value = _remaining();
    // Align to the wall-clock second so the pie flips with real time.
    final ms = DateTime.now().millisecondsSinceEpoch % 1000;
    _alignTimer = Timer(Duration(milliseconds: 1000 - ms), () {
      seconds.value = _remaining();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        seconds.value = _remaining();
      });
    });
  }

  static void release() {
    _refs--;
    if (_refs <= 0) {
      _refs = 0;
      _timer?.cancel();
      _timer = null;
      _alignTimer?.cancel();
      _alignTimer = null;
    }
  }
}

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
  Timer? _clipboardTimer;
  rust.TotpCode? _totp;
  int _window = -1;

  @override
  void initState() {
    super.initState();
    TotpTicker.acquire();
    TotpTicker.seconds.addListener(_onTick);
    _onTick();
  }

  @override
  void dispose() {
    TotpTicker.seconds.removeListener(_onTick);
    TotpTicker.release();
    _clipboardTimer?.cancel();
    super.dispose();
  }

  /// Rebuilds for the countdown every second, but only fetches a new
  /// code from Rust when the 30 second window rolls over.
  void _onTick() {
    final window = DateTime.now().millisecondsSinceEpoch ~/ 30000;
    if (window != _window) {
      _window = window;
      _refresh();
    } else if (mounted) {
      setState(() {});
    }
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
    showAppSnackBar(
      context,
      'Code copied. Clipboard clears in $clearSeconds seconds.',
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
    final remaining = TotpTicker.seconds.value;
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
                color: expiring ? const Color(0xFFFF453A) : Color(0xFF007AFF),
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
