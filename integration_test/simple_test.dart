import 'package:flutter_test/flutter_test.dart';
import 'package:shieldx/main.dart';
import 'package:shieldx/src/rust/frb_generated.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => await RustLib.init());
  testWidgets('Can call rust function', (WidgetTester tester) async {
    await tester.pumpWidget(const ShieldXApp());
    expect(find.textContaining('Result: `Hello, Tom!`'), findsOneWidget);
  });
}
