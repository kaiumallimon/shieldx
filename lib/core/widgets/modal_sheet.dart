import 'package:material_ui/material_ui.dart';

Future<T?> showModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  WidgetBuilder? headerBuilder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (context) => _ModalSheet(
      header: headerBuilder?.call(context),
      child: builder(context),
    ),
  );
}

class _ModalSheet extends StatelessWidget {
  const _ModalSheet({required this.child, this.header});

  final Widget child;

  /// Pinned above the scrolling content, e.g. a title + close button.
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    // Gesture bar / home indicator height; keep the sheet clear of it.
    final gestureInset = bottomInset > 0
        ? 0.0
        : MediaQuery.viewPaddingOf(context).bottom;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, 16 + bottomInset + gestureInset),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [Color(0xFF2C2C2E), Color(0xFF1C1C1E)]
                : const [Colors.white, Color(0xFFF2F2F7)],
          ),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(
            color: (isDark ? Colors.white : Colors.black).withValues(
              alpha: 0.10,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 16),
            Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(
                color: (isDark ? Colors.white : Colors.black).withValues(
                  alpha: 0.35,
                ),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 16),
            if (header != null) header!,
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
