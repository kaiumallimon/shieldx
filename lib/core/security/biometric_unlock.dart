import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Biometric unlock: the master password is kept in the platform secure
/// storage (Android Keystore / iOS Keychain) and only released to the
/// unlock flow after a successful fingerprint or face check.
abstract final class BiometricUnlock {
  static const _key = 'shieldx.master_password';
  static const _storage = FlutterSecureStorage();
  static final _auth = LocalAuthentication();

  static List<BiometricType>? _cachedTypes;
  static bool? _cachedEnabled;

  /// Warms the caches before the first frame so settings toggles render
  /// in their real state instead of animating from off to on.
  static Future<void> preload() async {
    _cachedTypes = await availableTypes();
    _cachedEnabled = await isEnabled;
  }

  static List<BiometricType>? get cachedTypes => _cachedTypes;
  static bool? get cachedEnabled => _cachedEnabled;

  static Future<List<BiometricType>> availableTypes() async {
    try {
      if (!await _auth.canCheckBiometrics) return const [];
      return await _auth.getAvailableBiometrics();
    } catch (_) {
      return const [];
    }
  }

  static Future<bool> get isSupported async =>
      (await availableTypes()).isNotEmpty;

  static String labelFor(List<BiometricType> types) {
    if (types.contains(BiometricType.face) &&
        types.contains(BiometricType.fingerprint)) {
      return 'fingerprint or face';
    }
    if (types.contains(BiometricType.face)) return 'face';
    if (types.contains(BiometricType.iris)) return 'iris';
    return 'fingerprint';
  }

  static Future<bool> get isEnabled async {
    try {
      return await _storage.read(key: _key) != null;
    } catch (_) {
      return false;
    }
  }

  static Future<bool>? _inFlight;
  static String? lastError;

  static Future<bool> _authenticate(String reason) {
    // The gate auto-prompts on open; a tap during that prompt must join
    // it, not start a second one (Android rejects that silently).
    return _inFlight ??= _runAuthenticate(reason).whenComplete(() {
      _inFlight = null;
    });
  }

  static Future<bool> _runAuthenticate(String reason) async {
    try {
      lastError = null;
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        // Survive the app briefly going to background (auto-lock,
        // notification shade) instead of cancelling the prompt.
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException catch (e) {
      lastError = switch (e.code) {
        LocalAuthExceptionCode.temporaryLockout =>
          'Too many attempts. Wait a moment, then try again.',
        LocalAuthExceptionCode.biometricLockout =>
          'Fingerprint is locked. Unlock with your master password.',
        LocalAuthExceptionCode.noBiometricsEnrolled =>
          'No fingerprint is enrolled on this device.',
        LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable =>
          'Fingerprint sensor is busy. Try again.',
        _ => null,
      };
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Shows the biometric prompt. Split from [store] so setup can prompt
  /// immediately, before the slow master-password verification.
  static Future<bool> confirmEnable() =>
      _authenticate('Confirm to enable biometric unlock');

  static Future<void> store(String masterPassword) async {
    await _storage.write(key: _key, value: masterPassword);
    _cachedEnabled = true;
  }

  /// Stores [masterPassword] after a successful biometric check.
  static Future<bool> enable(String masterPassword) async {
    if (!await confirmEnable()) return false;
    await store(masterPassword);
    return true;
  }

  static Future<void> disable() async {
    await _storage.delete(key: _key);
    _cachedEnabled = false;
  }

  /// Keeps the stored password in sync after a master-password change.
  static Future<void> updateIfEnabled(String newPassword) async {
    if (await isEnabled) {
      await _storage.write(key: _key, value: newPassword);
    }
  }

  /// Returns the stored master password after a successful biometric
  /// check, or null if cancelled/failed/not enabled.
  static Future<String?> unlockPassword() async {
    final stored = await _storage.read(key: _key);
    if (stored == null) return null;
    if (!await _authenticate('Unlock your ShieldX vault')) return null;
    return stored;
  }
}
