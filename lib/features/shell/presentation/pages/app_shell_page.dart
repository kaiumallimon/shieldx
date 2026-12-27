import 'package:collapsible_floating_nav/collapsible_floating_nav.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/widgets/app_top_bar.dart';

class AppShellPage extends StatefulWidget {
  const AppShellPage({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<AppShellPage> createState() => _AppShellPageState();
}

class _AppShellPageState extends State<AppShellPage> {
  final _navController = CollapsibleFloatingNavController();

  static const _destinations = [
    (
      icon: FluentIcons.home_24_regular,
      selectedIcon: FluentIcons.home_24_filled,
      label: 'Home',
    ),
    (
      icon: FluentIcons.wand_24_regular,
      selectedIcon: FluentIcons.wand_24_filled,
      label: 'Generator',
    ),
    (
      icon: FluentIcons.shield_keyhole_24_regular,
      selectedIcon: FluentIcons.shield_keyhole_24_filled,
      label: '2FA',
    ),
    (
      icon: FluentIcons.settings_24_regular,
      selectedIcon: FluentIcons.settings_24_filled,
      label: 'Settings',
    ),
  ];

  @override
  void dispose() {
    _navController.dispose();
    super.dispose();
  }

  void _onDestinationSelected(int index) {
    AppTopBar.fadeVisible.value = false;
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLargeScreen = MediaQuery.sizeOf(context).width >= 840;
    final theme = Theme.of(context);

    if (isLargeScreen) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: widget.navigationShell.currentIndex,
              onDestinationSelected: _onDestinationSelected,
              labelType: NavigationRailLabelType.all,
              backgroundColor: theme.colorScheme.surface,
              indicatorColor: const Color(0xFF007AFF).withValues(alpha: 0.16),
              selectedIconTheme: IconThemeData(color: Color(0xFF007AFF)),
              destinations: [
                for (final destination in _destinations)
                  NavigationRailDestination(
                    icon: Icon(destination.icon),
                    selectedIcon: Icon(destination.selectedIcon),
                    label: Text(destination.label),
                  ),
              ],
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
            ),
            Expanded(child: widget.navigationShell),
          ],
        ),
      );
    }

    return Scaffold(
      extendBody: true,
      body: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          AppTopBar.fadeVisible.value = notification.metrics.pixels > 4;
          return _navController.handleScrollNotification(notification);
        },
        child: widget.navigationShell,
      ),
      bottomNavigationBar: ValueListenableBuilder<bool>(
        valueListenable: _navController.collapsed,
        builder: (context, collapsed, _) => CollapsibleFloatingNav(
          selectedIndex: widget.navigationShell.currentIndex,
          onDestinationSelected: _onDestinationSelected,
          collapsed: collapsed,
          style: CollapsibleFloatingNavStyle(
            selectedColor: const Color(0xFF007AFF),
            indicatorColor: const Color(0xFF007AFF).withValues(alpha: 0.16),
            showFadeGradient: true,
            fadeHeight: 10,
            fadeColor: theme.scaffoldBackgroundColor,
          ),
          onExpand: _navController.expand,
          items: [
            for (final destination in _destinations)
              CollapsibleFloatingNavItem(
                icon: destination.icon,
                selectedIcon: destination.selectedIcon,
                label: destination.label,
              ),
          ],
        ),
      ),
    );
  }
}
