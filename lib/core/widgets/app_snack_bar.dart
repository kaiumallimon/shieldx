import 'dart:async';

import 'package:material_ui/material_ui.dart';

OverlayEntry? _currentEntry;
Timer? _dismissTimer;

/// The one snack bar used across ShieldX: a floating pill at the top of
/// the screen, styled by [SnackBarThemeData] in the app theme.
void showAppSnackBar(
  BuildContext? context,
  String message, {
  ScaffoldMessengerState? messenger,
}) {
  final ctx = context ?? messenger?.context;
  if (ctx == null) return;
  final overlay = Overlay.maybeOf(ctx, rootOverlay: true);
  if (overlay == null) {
    final state = messenger ?? ScaffoldMessenger.maybeOf(ctx);
    state?.hideCurrentSnackBar();
    state?.showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
    );
    return;
  }

  _dismissTimer?.cancel();
  _currentEntry?.remove();
  _currentEntry = null;

  final theme = Theme.of(ctx);
  final snackTheme = theme.snackBarTheme;
  final topPadding = MediaQuery.paddingOf(ctx).top;

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => Positioned(
      top: topPadding + 12,
      left: 16,
      right: 16,
      child: IgnorePointer(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1,
          child: _TopSnackBarPill(
            message: message,
            backgroundColor:
                snackTheme.backgroundColor ?? theme.colorScheme.inverseSurface,
            textStyle:
                snackTheme.contentTextStyle ??
                TextStyle(color: theme.colorScheme.onInverseSurface),
            shape:
                snackTheme.shape ??
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
          ),
        ),
      ),
    ),
  );

  _currentEntry = entry;
  overlay.insert(entry);
  _dismissTimer = Timer(const Duration(seconds: 3), () {
    if (_currentEntry == entry) {
      entry.remove();
      _currentEntry = null;
    }
  });
}

class _TopSnackBarPill extends StatefulWidget {
  const _TopSnackBarPill({
    required this.message,
    required this.backgroundColor,
    required this.textStyle,
    required this.shape,
  });

  final String message;
  final Color backgroundColor;
  final TextStyle textStyle;
  final ShapeBorder shape;

  @override
  State<_TopSnackBarPill> createState() => _TopSnackBarPillState();
}

class _TopSnackBarPillState extends State<_TopSnackBarPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, -0.6),
          end: Offset.zero,
        ).animate(curved),
        child: Material(
          color: widget.backgroundColor,
          shape: widget.shape,
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Text(
              widget.message,
              style: widget.textStyle,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
