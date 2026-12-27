import 'package:material_ui/material_ui.dart';
import 'package:shieldx/app.dart';
import 'package:shieldx/core/security/biometric_unlock.dart';
import 'package:shieldx/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:shieldx/src/rust/frb_generated.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustLib.init();
  final initialSettings = await SettingsCubit.loadInitial();
  await BiometricUnlock.preload();
  runApp(ShieldXApp(initialSettings: initialSettings));
}
