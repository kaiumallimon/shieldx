import 'dart:async';

import 'package:flutter/services.dart';

/// Copies a secret and clears it after [clearSeconds], unless the user
/// copied something else meanwhile. The timer lives here, not in a
/// widget, so closing the sheet or row that copied does not cancel it.
class ClipboardGuard {
  ClipboardGuard._();

  static Timer? _timer;

  static Future<void> copy(String value, int clearSeconds) async {
    await Clipboard.setData(ClipboardData(text: value));
    _timer?.cancel();
    _timer = Timer(Duration(seconds: clearSeconds), () async {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (data?.text == value) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    });
  }
}
