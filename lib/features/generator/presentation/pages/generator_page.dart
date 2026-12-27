import 'dart:async';

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:shieldx/core/widgets/app_top_bar.dart';
import 'package:shieldx/features/generator/presentation/widgets/password_strength.dart';
import 'package:shieldx/src/rust/api/generator_api.dart';

class GeneratorPage extends StatefulWidget {
  const GeneratorPage({super.key});

  @override
  State<GeneratorPage> createState() => _GeneratorPageState();
}

class _GeneratorPageState extends State<GeneratorPage> {
  double _length = 16;
  bool _lowercase = true;
  bool _uppercase = true;
  bool _numbers = true;
  bool _symbols = true;
  String _password = '';
  Timer? _clipboardTimer;

  @override
  void initState() {
    super.initState();
    _regenerate();
  }

  @override
  void dispose() {
    _clipboardTimer?.cancel();
    super.dispose();
  }

  Future<void> _regenerate() async {
    try {
      final password = await generatePassword(
        length: _length.round(),
        lowercase: _lowercase,
        uppercase: _uppercase,
        numbers: _numbers,
        symbols: _symbols,
      );
      if (mounted) setState(() => _password = password);
    } catch (_) {
      if (mounted) setState(() => _password = '');
    }
  }

  void _toggle(void Function() change, bool turningOff) {
    final enabled = [
      _lowercase,
      _uppercase,
      _numbers,
      _symbols,
    ].where((value) => value).length;
    if (turningOff && enabled <= 1) return;
    setState(change);
    _regenerate();
  }

  Future<void> _copy() async {
    if (_password.isEmpty) return;
    final copied = _password;
    await Clipboard.setData(ClipboardData(text: copied));
    _clipboardTimer?.cancel();
    _clipboardTimer = Timer(const Duration(seconds: 30), () async {
      final current = await Clipboard.getData(Clipboard.kTextPlain);
      if (current?.text == copied) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Password copied. Clipboard clears in 30 seconds.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: const AppTopBar(title: 'Generator'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 90, 16, 120),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      _password.isEmpty ? '—' : _password,
                      style: const TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 17,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    PasswordStrength(password: _password),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: _copy,
                          icon: const Icon(
                            FluentIcons.copy_24_regular,
                            size: 18,
                          ),
                          label: const Text('Copy'),
                        ),
                        const SizedBox(width: 10),
                        FilledButton.icon(
                          onPressed: _regenerate,
                          style: FilledButton.styleFrom(
                            backgroundColor: theme.colorScheme.primary
                                .withValues(alpha: 0.12),
                            foregroundColor: theme.colorScheme.primary,
                            overlayColor: Colors.transparent,
                            splashFactory: NoSplash.splashFactory,
                            shadowColor: Colors.transparent,
                          ),
                          icon: const Icon(
                            FluentIcons.arrow_clockwise_24_regular,
                            size: 18,
                          ),
                          label: const Text('Regenerate'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'OPTIONS',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 6,
                        ),
                        child: Row(
                          children: [
                            const Text(
                              'Length',
                              style: TextStyle(fontSize: 15),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${_length.round()}',
                              style: TextStyle(
                                fontFamily: 'JetBrainsMono',
                                fontSize: 12,
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.45,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: CupertinoSlider(
                                value: _length,
                                min: 8,
                                max: 64,
                                divisions: 56,
                                onChanged: (value) {
                                  setState(() => _length = value);
                                  _regenerate();
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1, indent: 18),
                      _OptionRow(
                        label: 'Lowercase',
                        example: 'a-z',
                        value: _lowercase,
                        onChanged: (value) =>
                            _toggle(() => _lowercase = value, !value),
                      ),
                      const Divider(height: 1, indent: 18),
                      _OptionRow(
                        label: 'Uppercase',
                        example: 'A-Z',
                        value: _uppercase,
                        onChanged: (value) =>
                            _toggle(() => _uppercase = value, !value),
                      ),
                      const Divider(height: 1, indent: 18),
                      _OptionRow(
                        label: 'Numbers',
                        example: '0-9',
                        value: _numbers,
                        onChanged: (value) =>
                            _toggle(() => _numbers = value, !value),
                      ),
                      const Divider(height: 1, indent: 18),
                      _OptionRow(
                        label: 'Symbols',
                        example: '!@#%',
                        value: _symbols,
                        onChanged: (value) =>
                            _toggle(() => _symbols = value, !value),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.label,
    required this.example,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String example;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      child: Row(
        children: [
          Text(label, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 8),
          Text(
            example,
            style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurface
                  .withValues(alpha: 0.45),
            ),
          ),
          const Spacer(),
          CupertinoSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
