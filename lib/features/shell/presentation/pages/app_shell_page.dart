import 'package:collapsible_floating_nav/collapsible_floating_nav.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class AppShellPage extends StatefulWidget {
  const AppShellPage({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<AppShellPage> createState() => _AppShellPageState();
}

class _AppShellPageState extends State<AppShellPage> {
  final _navController = CollapsibleFloatingNavController();

  @override
  void dispose() {
    _navController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: NotificationListener<ScrollNotification>(
        onNotification: _navController.handleScrollNotification,
        child: widget.navigationShell,
      ),
      bottomNavigationBar: ValueListenableBuilder<bool>(
        valueListenable: _navController.collapsed,
        builder: (context, collapsed, _) => CollapsibleFloatingNav(
          selectedIndex: widget.navigationShell.currentIndex,
          onDestinationSelected: (index) {
            widget.navigationShell.goBranch(
              index,
              initialLocation: index == widget.navigationShell.currentIndex,
            );
          },
          collapsed: collapsed,
          onExpand: _navController.expand,
          items: const [
            CollapsibleFloatingNavItem(
              icon: FluentIcons.shield_24_regular,
              selectedIcon: FluentIcons.shield_24_filled,
              label: 'Vault',
            ),
            CollapsibleFloatingNavItem(
              icon: FluentIcons.wand_24_regular,
              selectedIcon: FluentIcons.wand_24_filled,
              label: 'Generator',
            ),
            CollapsibleFloatingNavItem(
              icon: FluentIcons.settings_24_regular,
              selectedIcon: FluentIcons.settings_24_filled,
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }
}
