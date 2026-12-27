import 'package:material_ui/material_ui.dart';
import 'package:shieldx/app.dart';
import 'package:shieldx/src/rust/frb_generated.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustLib.init();
  runApp(const ShieldXApp());
}
