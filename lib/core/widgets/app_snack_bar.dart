import 'package:material_ui/material_ui.dart';

/// The one snack bar used across ShieldX: a floating pill above the
/// bottom navigation, styled by [SnackBarThemeData] in the app theme.
void showAppSnackBar(
  BuildContext? context,
  String message, {
  ScaffoldMessengerState? messenger,
}) {
  final state = messenger ?? ScaffoldMessenger.of(context!);
  state.hideCurrentSnackBar();
  state.showSnackBar(
    SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
  );
}
