import 'package:flutter_test/flutter_test.dart';
import 'package:shieldx/core/security/clipboard_guard.dart';

void main() {
  test('ClipboardGuard exposes a copy helper', () {
    expect(ClipboardGuard.copy, isA<Function>());
  });
}
