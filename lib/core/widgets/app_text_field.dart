import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:material_ui/material_ui.dart';

/// iOS 26 inspired text field: soft system fill, generous corner radius,
/// no visible border, and a subtle focus ring.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hintText,
    this.prefixIcon,
    this.obscureText = false,
    this.showVisibilityToggle = false,
    this.autofocus = false,
    this.enabled = true,
    this.required = false,
    this.errorText,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.onChanged,
    this.suffixIcon,
    this.onSuffixTap,
    this.suffixTooltip,
    this.minLines,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String label;
  final String? hintText;
  final IconData? prefixIcon;
  final bool obscureText;
  final bool showVisibilityToggle;
  final bool autofocus;
  final bool enabled;
  final bool required;
  final String? errorText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final IconData? suffixIcon;
  final VoidCallback? onSuffixTap;
  final String? suffixTooltip;
  final int? minLines;
  final int? maxLines;

  bool get isTextArea => (minLines ?? 1) > 1;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  final _focusNode = FocusNode();
  late bool _obscured = widget.obscureText;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(AppTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _focusNode.hasFocus) _focusNode.unfocus();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // iOS tertiarySystemFill.
    final fillColor = isDark
        ? const Color(0xFF767680).withValues(alpha: 0.24)
        : const Color(0xFF767680).withValues(alpha: 0.12);

    final radius = BorderRadius.circular(widget.isTextArea ? 18 : 999);

    OutlineInputBorder border(Color color, double width) {
      return OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 7),
          child: Text.rich(
            TextSpan(
              text: widget.label,
              children: [
                if (widget.required)
                  const TextSpan(
                    text: ' *',
                    style: TextStyle(color: Color(0xFFD70015)),
                  ),
              ],
            ),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
            ),
          ),
        ),
        TextField(
          controller: widget.controller,
          focusNode: _focusNode,
          obscureText: _obscured,
          autofocus: widget.autofocus,
          enabled: widget.enabled,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          onSubmitted: widget.onSubmitted,
          onChanged: widget.onChanged,
          minLines: widget.minLines,
          maxLines: widget.maxLines,
          style: const TextStyle(fontSize: 14),
          cursorColor: theme.colorScheme.onSurface,
          decoration: InputDecoration(
            hintText: widget.hintText,
            hintStyle: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
            ),
            filled: true,
            fillColor: fillColor,
            isDense: true,
            contentPadding: EdgeInsets.symmetric(
              horizontal: 18,
              vertical: widget.isTextArea ? 16 : 15,
            ),
            prefixIcon: widget.prefixIcon == null
                ? null
                : Icon(
                    widget.prefixIcon,
                    size: 20,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
                  ),
            suffixIcon: widget.suffixIcon != null
                ? IconButton(
                    tooltip: widget.suffixTooltip,
                    onPressed: widget.onSuffixTap,
                    icon: Icon(
                      widget.suffixIcon,
                      size: 20,
                      color: const Color(0xFF007AFF),
                    ),
                  )
                : widget.showVisibilityToggle
                ? IconButton(
                    tooltip: _obscured ? 'Show password' : 'Hide password',
                    onPressed: () => setState(() => _obscured = !_obscured),
                    icon: Icon(
                      _obscured
                          ? FluentIcons.eye_24_regular
                          : FluentIcons.eye_off_24_regular,
                      size: 20,
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.45,
                      ),
                    ),
                  )
                : null,
            border: border(Colors.transparent, 0),
            focusedBorder: border(
              widget.errorText != null
                  ? const Color(0xFFD70015)
                  : theme.colorScheme.onSurface.withValues(alpha: 0.25),
              1.2,
            ),
            enabledBorder: widget.errorText != null
                ? border(const Color(0xFFD70015), 1.2)
                : border(Colors.transparent, 0),
          ),
        ),
        if (widget.errorText != null)
          Padding(
            padding: const EdgeInsets.only(left: 6, top: 6),
            child: Text(
              widget.errorText!,
              style: const TextStyle(fontSize: 13, color: Color(0xFFD70015)),
            ),
          ),
      ],
    );
  }
}
