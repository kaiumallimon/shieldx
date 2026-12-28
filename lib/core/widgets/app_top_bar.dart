import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:material_ui/material_ui.dart';

class AppTopBarAction {
  const AppTopBarAction({
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.isDestructive = false,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;
  final bool isDestructive;
}

/// iOS 26 style top bar inspired by MediTouch: content floats over a color
/// fade (solid at the top, transparent below the bar). No backdrop blur, so
/// scrolling stays smooth.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  /// Fade shows only once content scrolls under the bar.
  static final ValueNotifier<bool> fadeVisible = ValueNotifier(false);

  const AppTopBar({
    super.key,
    this.title,
    this.actions = const [],
    this.onBack,
    this.centerTitle,
  });

  final String? title;
  final List<AppTopBarAction> actions;
  final VoidCallback? onBack;
  final bool? centerTitle;

  @override
  Size get preferredSize => const Size.fromHeight(54);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg = theme.scaffoldBackgroundColor;
    final topPadding = MediaQuery.paddingOf(context).top;
    final shouldCenter = centerTitle ?? onBack != null;
    final hasTitle = title != null && title!.trim().isNotEmpty;

    return SizedBox(
      height: topPadding + 54,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: topPadding + 54 + 64,
            child: IgnorePointer(
              child: ValueListenableBuilder<bool>(
                valueListenable: fadeVisible,
                builder: (context, visible, child) => AnimatedOpacity(
                  opacity: visible ? 1 : 0,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                  child: child,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        bg.withValues(alpha: 1),
                        bg.withValues(alpha: 0.98),
                        bg.withValues(alpha: 0.90),
                        bg.withValues(alpha: 0.72),
                        bg.withValues(alpha: 0.45),
                        bg.withValues(alpha: 0.18),
                        bg.withValues(alpha: 0),
                      ],
                      stops: const [0, 0.35, 0.50, 0.65, 0.80, 0.92, 1],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: SizedBox(
                height: 52,
                child: Row(
                  children: [
                    if (onBack != null) ...[
                      _circleButton(
                        context,
                        icon: FluentIcons.chevron_left_24_regular,
                        onPressed: onBack!,
                        isDark: isDark,
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: !hasTitle
                          ? const SizedBox.shrink()
                          : shouldCenter
                          ? Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF2C2C2E)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.14)
                                        : Colors.black.withValues(alpha: 0.08),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: isDark ? 0.35 : 0.06,
                                      ),
                                      blurRadius: 12,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Text(
                                  title ?? ' ',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Newsreader',
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme.onSurface,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                              ),
                            )
                          : Text(
                              title ?? ' ',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Newsreader',
                                fontSize: 24,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurface,
                                letterSpacing: -0.4,
                              ),
                            ),
                    ),
                    // Balance the back button so a centered title is
                    // centered on the screen, not in the leftover space.
                    if (shouldCenter && onBack != null && actions.isEmpty)
                      const SizedBox(width: 58),
                    for (final action in actions.take(3)) ...[
                      const SizedBox(width: 8),
                      _circleButton(
                        context,
                        icon: action.icon,
                        onPressed: action.onPressed,
                        isDark: isDark,
                        tooltip: action.tooltip,
                        isDestructive: action.isDestructive,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _circleButton(
    BuildContext context, {
    required IconData icon,
    required VoidCallback onPressed,
    required bool isDark,
    String? tooltip,
    bool isDestructive = false,
  }) {
    final button = InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(100),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2C2C2E) : Colors.white,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.14)
                : Colors.black.withValues(alpha: 0.08),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          child: Icon(
            icon,
            size: 22,
            color: isDestructive
                ? const Color(0xFFFF453A)
                : Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}
