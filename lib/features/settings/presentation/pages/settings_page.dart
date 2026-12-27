import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/widgets/app_top_bar.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: const AppTopBar(title: 'Settings'),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 90, 16, 120),
        itemCount: 30,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) => ListTile(
          tileColor: Theme.of(context).colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          leading: const Icon(FluentIcons.settings_24_regular),
          title: Text('Settings placeholder ${index + 1}'),
          subtitle: const Text('Scroll to test the bottom navigation bar'),
        ),
      ),
    );
  }
}
