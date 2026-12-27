import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// Site favicon for an entry, fetched once from the site itself and
/// cached on disk (app support / favicons per domain), so it never
/// re-downloads on later launches. Falls back to the initial tile
/// while loading, offline, or when the site has no usable icon.
class EntryIcon extends StatefulWidget {
  const EntryIcon({
    super.key,
    required this.url,
    required this.fallback,
    this.size = 38,
  });

  final String url;
  final Widget fallback;
  final double size;

  @override
  State<EntryIcon> createState() => _EntryIconState();
}

class _EntryIconState extends State<EntryIcon> {
  static final _memory = <String, File?>{};
  static final _inFlight = <String, Future<File?>>{};

  File? _file;

  String? get _domain {
    var raw = widget.url.trim();
    if (raw.isNotEmpty && !raw.contains('://')) raw = 'https://$raw';
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.host.isEmpty) return null;
    return uri.host.toLowerCase();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(EntryIcon old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _file = null;
      _load();
    }
  }

  Future<void> _load() async {
    final domain = _domain;
    if (domain == null) return;
    if (_memory.containsKey(domain)) {
      if (mounted) setState(() => _file = _memory[domain]);
      return;
    }
    final file = await (_inFlight[domain] ??= _fetch(domain));
    _inFlight.remove(domain);
    _memory[domain] = file;
    if (mounted) setState(() => _file = file);
  }

  Future<File?> _fetch(String domain) async {
    try {
      final dir = Directory(
        '${(await getApplicationSupportDirectory()).path}/favicons',
      );
      final cached = File('${dir.path}/$domain');
      if (await cached.exists() && await cached.length() > 0) {
        return cached;
      }
      // Ask the site itself; no third-party icon service sees the domain.
      for (final path in ['/apple-touch-icon.png', '/favicon.ico']) {
        final bytes = await _download('https://$domain$path');
        if (bytes == null) continue;
        await dir.create(recursive: true);
        await cached.writeAsBytes(bytes, flush: true);
        return cached;
      }
    } catch (_) {
      // Offline or blocked: keep the initial tile, retry next launch.
    }
    return null;
  }

  Future<List<int>?> _download(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, 'ShieldX');
      final response = await request.close().timeout(
        const Duration(seconds: 6),
      );
      if (response.statusCode != 200) return null;
      final bytes = <int>[];
      await for (final chunk in response) {
        bytes.addAll(chunk);
        if (bytes.length > 512 * 1024) return null;
      }
      return _looksLikeImage(bytes) ? bytes : null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  bool _looksLikeImage(List<int> b) {
    if (b.length < 8) return false;
    final png = b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47;
    final ico = b[0] == 0 && b[1] == 0 && b[2] == 1 && b[3] == 0;
    final jpg = b[0] == 0xFF && b[1] == 0xD8;
    final gif = b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46;
    return png || ico || jpg || gif;
  }

  @override
  Widget build(BuildContext context) {
    final file = _file;
    if (file == null) return widget.fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.file(
        file,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => widget.fallback,
      ),
    );
  }
}
