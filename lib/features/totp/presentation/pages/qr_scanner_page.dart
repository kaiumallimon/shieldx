import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class ScannedTotp {
  const ScannedTotp({
    required this.title,
    required this.username,
    required this.secret,
  });
  final String title;
  final String username;
  final String secret;
}

ScannedTotp? parseOtpAuth(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || uri.scheme != 'otpauth' || uri.host != 'totp') return null;
  final secret = uri.queryParameters['secret']?.trim() ?? '';
  if (secret.isEmpty) return null;
  final label = Uri.decodeComponent(uri.path.replaceFirst('/', ''));
  final issuer = uri.queryParameters['issuer']?.trim() ?? '';
  var title = issuer;
  var username = label;
  if (label.contains(':')) {
    final parts = label.split(':');
    if (title.isEmpty) title = parts.first.trim();
    username = parts.sublist(1).join(':').trim();
  }
  if (title.isEmpty) title = username;
  return ScannedTotp(title: title, username: username, secret: secret);
}

Future<ScannedTotp?> scanTotpQr(BuildContext context) {
  return Navigator.of(context, rootNavigator: true).push<ScannedTotp>(
    MaterialPageRoute(builder: (_) => const _QrScannerPage()),
  );
}

class _QrScannerPage extends StatefulWidget {
  const _QrScannerPage();
  @override
  State<_QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<_QrScannerPage> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  var _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null) continue;
      final parsed = parseOtpAuth(raw);
      if (parsed != null) {
        _handled = true;
        Navigator.pop(context, parsed);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect),
          Center(
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(28),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(
                        FluentIcons.dismiss_24_regular,
                        color: Colors.white,
                      ),
                    ),
                    const Expanded(
                      child: Text(
                        'Scan QR code',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _controller.toggleTorch(),
                      icon: const Icon(
                        FluentIcons.flashlight_24_regular,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                const Padding(
                  padding: EdgeInsets.fromLTRB(32, 0, 32, 48),
                  child: Text(
                    'Point the camera at the 2FA QR code shown by the site.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
