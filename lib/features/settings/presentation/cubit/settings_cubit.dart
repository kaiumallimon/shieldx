import 'dart:convert';
import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

class SettingsState {
  const SettingsState({
    this.themeMode = ThemeMode.light,
    this.autoLockMinutes = 5,
    this.lockOnBackground = true,
    this.clipboardSeconds = 30,
  });

  final ThemeMode themeMode;
  final int autoLockMinutes; // 0 = never
  final bool lockOnBackground;
  final int clipboardSeconds;

  SettingsState copyWith({
    ThemeMode? themeMode,
    int? autoLockMinutes,
    bool? lockOnBackground,
    int? clipboardSeconds,
  }) {
    return SettingsState(
      themeMode: themeMode ?? this.themeMode,
      autoLockMinutes: autoLockMinutes ?? this.autoLockMinutes,
      lockOnBackground: lockOnBackground ?? this.lockOnBackground,
      clipboardSeconds: clipboardSeconds ?? this.clipboardSeconds,
    );
  }

  Map<String, dynamic> toJson() => {
    'themeMode': themeMode.name,
    'autoLockMinutes': autoLockMinutes,
    'lockOnBackground': lockOnBackground,
    'clipboardSeconds': clipboardSeconds,
  };

  factory SettingsState.fromJson(Map<String, dynamic> json) {
    return SettingsState(
      themeMode: ThemeMode.values.firstWhere(
        (m) => m.name == json['themeMode'],
        orElse: () => ThemeMode.light,
      ),
      autoLockMinutes: json['autoLockMinutes'] as int? ?? 5,
      lockOnBackground: json['lockOnBackground'] as bool? ?? true,
      clipboardSeconds: json['clipboardSeconds'] as int? ?? 30,
    );
  }
}

class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit([super.initialState = const SettingsState()]);

  /// Loads persisted settings before the first frame so toggles render
  /// in their real state instead of animating from a default.
  static Future<SettingsState> loadInitial() async {
    try {
      final dir = await getApplicationSupportDirectory();
      final file = File('${dir.path}/shieldx.settings.json');
      if (await file.exists()) {
        final json = jsonDecode(await file.readAsString());
        if (json is Map<String, dynamic>) {
          return SettingsState.fromJson(json);
        }
      }
    } catch (_) {}
    return const SettingsState();
  }

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/shieldx.settings.json');
  }

  Future<void> _save() async {
    try {
      final file = await _file();
      await file.writeAsString(jsonEncode(state.toJson()));
    } catch (_) {}
  }

  /// Back to first-install defaults and removes the settings file.
  Future<void> resetToDefaults() async {
    emit(const SettingsState());
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  void setThemeMode(ThemeMode mode) {
    emit(state.copyWith(themeMode: mode));
    _save();
  }

  void setAutoLockMinutes(int minutes) {
    emit(state.copyWith(autoLockMinutes: minutes));
    _save();
  }

  void setLockOnBackground(bool value) {
    emit(state.copyWith(lockOnBackground: value));
    _save();
  }

  void setClipboardSeconds(int seconds) {
    emit(state.copyWith(clipboardSeconds: seconds));
    _save();
  }
}
