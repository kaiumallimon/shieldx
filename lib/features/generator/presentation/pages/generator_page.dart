import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/widgets/app_top_bar.dart';
import 'package:shieldx/features/generator/presentation/widgets/password_strength.dart';
import 'package:shieldx/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:shieldx/features/vault/presentation/widgets/add_entry_sheet.dart';
import 'package:shieldx/src/rust/api/generator_api.dart';
import 'package:shieldx/features/settings/presentation/cubit/settings_cubit.dart';

enum _Mode { password, passphrase, pin }

class GeneratorPage extends StatefulWidget {
  const GeneratorPage({super.key});

  @override
  State<GeneratorPage> createState() => _GeneratorPageState();
}

class _GeneratorPageState extends State<GeneratorPage> {
  _Mode _mode = _Mode.password;
  String _password = '';
  final List<String> _history = [];

  double _length = 16;
  bool _lowercase = true;
  bool _uppercase = true;
  bool _numbers = true;
  bool _symbols = true;
  bool _excludeAmbiguous = false;
  bool _avoidRepeats = false;

  double _wordCount = 5;
  String _separator = '-';
  bool _capitalize = true;
  bool _includeNumber = true;

  double _pinLength = 6;

  @override
  void initState() {
    super.initState();
    _regenerate();
  }

  int get _enabledCount =>
      [_lowercase, _uppercase, _numbers, _symbols].where((v) => v).length;

  double get _entropyBits {
    switch (_mode) {
      case _Mode.password:
        var pool = 0;
        if (_lowercase) pool += _excludeAmbiguous ? 25 : 26;
        if (_uppercase) pool += _excludeAmbiguous ? 24 : 26;
        if (_numbers) pool += _excludeAmbiguous ? 8 : 10;
        if (_symbols) pool += 26;
        if (pool == 0) return 0;
        return _length * (math.log(pool) / math.ln2);
      case _Mode.passphrase:
        // 471-word list in Rust.
        var bits = _wordCount * (math.log(471) / math.ln2);
        if (_includeNumber) bits += math.log(_wordCount * 10) / math.ln2;
        return bits;
      case _Mode.pin:
        return _pinLength * (math.log(10) / math.ln2);
    }
  }

  Future<void> _regenerate({bool recordHistory = false}) async {
    final String generated;
    switch (_mode) {
      case _Mode.password:
        generated = await generatePasswordExt(
          length: _length.round(),
          lowercase: _lowercase,
          uppercase: _uppercase,
          numbers: _numbers,
          symbols: _symbols,
          excludeAmbiguous: _excludeAmbiguous,
          avoidRepeats: _avoidRepeats,
        );
      case _Mode.passphrase:
        generated = await generatePassphrase(
          wordCount: _wordCount.round(),
          separator: _separator,
          capitalize: _capitalize,
          includeNumber: _includeNumber,
        );
      case _Mode.pin:
        generated = await generatePin(length: _pinLength.round());
    }
    if (!mounted) return;
    setState(() {
      if (recordHistory && _password.isNotEmpty && _password != generated) {
        _history.insert(0, _password);
        if (_history.length > 5) _history.removeLast();
      }
      _password = generated;
    });
  }

  void _toggle(void Function() apply, bool turningOff) {
    if (turningOff && _enabledCount == 1) return;
    setState(apply);
    _regenerate();
  }

  Future<void> _copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Password copied. Clipboard clears in '
          '${context.read<SettingsCubit>().state.clipboardSeconds} seconds.',
        ),
      ),
    );
    Future.delayed(
      Duration(seconds: context.read<SettingsCubit>().state.clipboardSeconds),
      () async {
        final data = await Clipboard.getData(Clipboard.kTextPlain);
        if (data?.text == value) {
          await Clipboard.setData(const ClipboardData(text: ''));
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocListener<VaultBloc, VaultState>(
      listenWhen: (previous, current) => current is VaultLocked,
      listener: (context, state) {
        // History lives only in memory; wipe it when the vault locks.
        setState(() {
          _history.clear();
          _password = '';
        });
      },
      child: Scaffold(
        appBar: const AppTopBar(title: 'Generator'),
        extendBodyBehindAppBar: true,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                MediaQuery.paddingOf(context).top + 66,
                16,
                120,
              ),
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: AnimatedAlign(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment(-1 + _mode.index * 1.0, 0),
                          child: FractionallySizedBox(
                            widthFactor: 1 / 3,
                            heightFactor: 1,
                            child: Container(
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 6,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (final (mode, label) in [
                            (_Mode.password, 'Password'),
                            (_Mode.passphrase, 'Passphrase'),
                            (_Mode.pin, 'PIN'),
                          ])
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  if (_mode == mode) return;
                                  setState(() => _mode = mode);
                                  _regenerate();
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 9,
                                  ),
                                  child: Text(
                                    label,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: _mode == mode
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: theme.colorScheme.onSurface
                                          .withValues(
                                            alpha: _mode == mode ? 1 : 0.55,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        _password,
                        style: const TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 17,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: PasswordStrength(password: _password),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '~${_entropyBits.round()} bits',
                            style: TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontSize: 12,
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.55,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilledButton.icon(
                            onPressed: () => _copy(_password),
                            icon: const Icon(
                              FluentIcons.copy_24_regular,
                              size: 18,
                            ),
                            label: const Text('Copy'),
                          ),
                          FilledButton.icon(
                            onPressed: () => _regenerate(recordHistory: true),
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
                          FilledButton.icon(
                            onPressed: () => showAddEntrySheet(
                              context,
                              initialPassword: _password,
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.06),
                              foregroundColor: theme.colorScheme.onSurface,
                              overlayColor: Colors.transparent,
                              splashFactory: NoSplash.splashFactory,
                              shadowColor: Colors.transparent,
                            ),
                            icon: const Icon(
                              FluentIcons.add_24_regular,
                              size: 18,
                            ),
                            label: const Text('Save to vault'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _optionsCard(theme),
                if (_history.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(
                    'HISTORY',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.45,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(26),
                      child: Column(
                        children: [
                          for (var i = 0; i < _history.length; i++) ...[
                            if (i > 0) const Divider(height: 1, indent: 18),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(18, 10, 8, 10),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _history[i],
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'JetBrainsMono',
                                        fontSize: 13,
                                        color: theme.colorScheme.onSurface
                                            .withValues(alpha: 0.7),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () => _copy(_history[i]),
                                    icon: const Icon(
                                      FluentIcons.copy_24_regular,
                                      size: 18,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _optionsCard(ThemeData theme) {
    final rows = switch (_mode) {
      _Mode.password => _passwordRows(),
      _Mode.passphrase => _passphraseRows(),
      _Mode.pin => _pinRows(),
    };
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(26),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const Divider(height: 1, indent: 18),
              rows[i],
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _passwordRows() {
    return [
      _SliderRow(
        label: 'Length',
        valueLabel: '${_length.round()}',
        value: _length,
        min: 8,
        max: 64,
        divisions: 56,
        onChanged: (value) {
          setState(() => _length = value);
          _regenerate();
        },
      ),
      _OptionRow(
        label: 'Lowercase',
        example: 'a-z',
        value: _lowercase,
        onChanged: (value) => _toggle(() => _lowercase = value, !value),
      ),
      _OptionRow(
        label: 'Uppercase',
        example: 'A-Z',
        value: _uppercase,
        onChanged: (value) => _toggle(() => _uppercase = value, !value),
      ),
      _OptionRow(
        label: 'Numbers',
        example: '0-9',
        value: _numbers,
        onChanged: (value) => _toggle(() => _numbers = value, !value),
      ),
      _OptionRow(
        label: 'Symbols',
        example: '!@#%',
        value: _symbols,
        onChanged: (value) => _toggle(() => _symbols = value, !value),
      ),
      _OptionRow(
        label: 'Exclude ambiguous',
        example: '0O1lI',
        value: _excludeAmbiguous,
        onChanged: (value) {
          setState(() => _excludeAmbiguous = value);
          _regenerate();
        },
      ),
      _OptionRow(
        label: 'Avoid repeats',
        example: 'aa',
        value: _avoidRepeats,
        onChanged: (value) {
          setState(() => _avoidRepeats = value);
          _regenerate();
        },
      ),
    ];
  }

  List<Widget> _passphraseRows() {
    return [
      _SliderRow(
        label: 'Words',
        valueLabel: '${_wordCount.round()}',
        value: _wordCount,
        min: 3,
        max: 10,
        divisions: 7,
        onChanged: (value) {
          setState(() => _wordCount = value);
          _regenerate();
        },
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            const Text('Separator', style: TextStyle(fontSize: 15)),
            const Spacer(),
            for (final sep in ['-', '_', '.', ' '])
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                  padding: EdgeInsets.zero,
                  label: Text(sep == ' ' ? 'space' : sep),
                  selected: _separator == sep,
                  onSelected: (_) {
                    setState(() => _separator = sep);
                    _regenerate();
                  },
                ),
              ),
          ],
        ),
      ),
      _OptionRow(
        label: 'Capitalize',
        example: 'Word',
        value: _capitalize,
        onChanged: (value) {
          setState(() => _capitalize = value);
          _regenerate();
        },
      ),
      _OptionRow(
        label: 'Include number',
        example: 'word7',
        value: _includeNumber,
        onChanged: (value) {
          setState(() => _includeNumber = value);
          _regenerate();
        },
      ),
    ];
  }

  List<Widget> _pinRows() {
    return [
      _SliderRow(
        label: 'Digits',
        valueLabel: '${_pinLength.round()}',
        value: _pinLength,
        min: 4,
        max: 12,
        divisions: 8,
        onChanged: (value) {
          setState(() => _pinLength = value);
          _regenerate();
        },
      ),
    ];
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Row(
        children: [
          Text(label, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 8),
          Text(
            valueLabel,
            style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurface
                  .withValues(alpha: 0.45),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: CupertinoSlider(
              value: value,
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
            ),
          ),
        ],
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
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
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
