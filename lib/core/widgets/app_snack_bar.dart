import 'dart:async';

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:material_ui/material_ui.dart';

enum AppSnackBarType { success, error, info }

/// Root navigator, wired into the router so the toast can always
/// reach the topmost overlay even from modal sheets or after an
/// awaited flow whose context is gone.
final rootNavigatorKey = GlobalKey<NavigatorState>();

OverlayEntry? _activeEntry;
VoidCallback? _dismissActive;

/// The one snack bar used across ShieldX, based on the MediTouch toast:
/// a compact floating pill at the top, white in light theme and black
/// in dark theme, with a type icon. Solid surface, no blur.
void showAppSnackBar(
  BuildContext? context,
  String message, {
  ScaffoldMessengerState? messenger,
  AppSnackBarType type = AppSnackBarType.info,
}) {
  _dismissActive?.call();
  _removeActive();

  // The root navigator state owns the topmost overlay; its context
  // sits above that overlay, so go through the state, not context.
  final fallbackContext = (context?.mounted ?? false)
      ? context
      : messenger?.context;
  final overlay =
      rootNavigatorKey.currentState?.overlay ??
      (fallbackContext == null
          ? null
          : Overlay.maybeOf(fallbackContext, rootOverlay: true));
  if (overlay == null) return;

  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _ToastOverlayWidget(
      message: message,
      type: type,
      duration: const Duration(milliseconds: 2600),
      onRegisterDismiss: (fn) => _dismissActive = fn,
      onDismissed: () {
        if (_activeEntry == entry) _removeActive();
      },
    ),
  );

  _activeEntry = entry;
  overlay.insert(entry);
}

void _removeActive() {
  _activeEntry?.remove();
  _activeEntry = null;
  _dismissActive = null;
}

class _ToastOverlayWidget extends StatefulWidget {
  const _ToastOverlayWidget({
    required this.message,
    required this.type,
    required this.duration,
    required this.onRegisterDismiss,
    required this.onDismissed,
  });

  final String message;
  final AppSnackBarType type;
  final Duration duration;
  final ValueChanged<VoidCallback> onRegisterDismiss;
  final VoidCallback onDismissed;

  @override
  State<_ToastOverlayWidget> createState() => _ToastOverlayWidgetState();
}

class _ToastOverlayWidgetState extends State<_ToastOverlayWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  Timer? _timer;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 200),
    );
    _slide = Tween<Offset>(begin: const Offset(0, -0.35), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _controller,
            curve: const Cubic(0.22, 1.0, 0.36, 1.0),
            reverseCurve: Curves.easeIn,
          ),
        );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);

    widget.onRegisterDismiss(_dismissNow);
    _controller.forward();
    _timer = Timer(widget.duration, _dismissNow);
  }

  Future<void> _dismissNow() async {
    if (_isDismissing || !mounted) return;
    _isDismissing = true;
    _timer?.cancel();
    await _controller.reverse();
    if (mounted) widget.onDismissed();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topPadding = MediaQuery.paddingOf(context).top;

    final (
      IconData icon,
      Color iconColor,
      Color iconBg,
    ) = switch (widget.type) {
      AppSnackBarType.success => (
        FluentIcons.checkmark_circle_24_filled,
        isDark ? const Color(0xFF30D158) : const Color(0xFF059669),
        isDark ? const Color(0xFF13281C) : const Color(0xFFECFDF5),
      ),
      AppSnackBarType.error => (
        FluentIcons.warning_24_filled,
        isDark ? const Color(0xFFFF6961) : const Color(0xFFDC2626),
        isDark ? const Color(0xFF2C1518) : const Color(0xFFFEF2F2),
      ),
      AppSnackBarType.info => (
        FluentIcons.info_24_filled,
        const Color(0xFF007AFF),
        isDark ? const Color(0xFF0A2540) : const Color(0xFFEAF3FF),
      ),
    };

    return Positioned(
      top: topPadding + 10,
      left: 16,
      right: 16,
      child: Material(
        color: Colors.transparent,
        child: GestureDetector(
          onVerticalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0) < -150) {
              _dismissNow();
            }
          },
          child: SlideTransition(
            position: _slide,
            child: FadeTransition(
              opacity: _fade,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.38 : 0.10,
                          ),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1C1C1E)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.14)
                                : const Color(0xFFE5E5EA),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: iconBg,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(icon, size: 16, color: iconColor),
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                widget.message,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? Colors.white : Colors.black,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
