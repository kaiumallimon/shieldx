import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:material_ui/material_ui.dart';

/// The pill search field used on Home and Authenticator.
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.hintText,
    required this.onChanged,
  });

  final String hintText;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(999),
      borderSide: BorderSide.none,
    );
    return TextField(
      onChanged: onChanged,
      style: const TextStyle(fontSize: 14),
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: const Icon(FluentIcons.search_24_regular, size: 20),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 42,
          minHeight: 20,
        ),
        contentPadding: const EdgeInsets.only(right: 16),
        filled: true,
        fillColor: const Color(0xFF767680)
            .withValues(alpha: isDark ? 0.24 : 0.12),
        border: border,
        enabledBorder: border,
        focusedBorder: border,
      ),
    );
  }
}
