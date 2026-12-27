import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shieldx/core/security/biometric_unlock.dart';
import 'package:shieldx/features/vault/data/datasources/vault_local_data_source.dart';
import 'package:shieldx/src/rust/api/vault_api.dart' as rust;

/// Optional end-to-end encrypted sync. Only the already-encrypted vault
/// file is uploaded; the server never sees the master password, the
/// vault key, or any plaintext. Auth uses a key derived in Rust from
/// the master password with a separate salt.
class SyncException implements Exception {
  const SyncException(this.message);

  final String message;

  @override
  String toString() => message;
}

enum SyncOutcome { pushed, pulled, upToDate, pulledNeedsUnlock }

class SyncAccount {
  const SyncAccount({
    required this.email,
    required this.lastVersion,
    this.lastSyncedAt,
  });

  final String email;
  final int lastVersion;
  final DateTime? lastSyncedAt;
}

class VaultVersion {
  const VaultVersion({required this.version, required this.updatedAt});

  final int version;
  final DateTime updatedAt;
}

class SyncService {
  SyncService._();

  static final SyncService instance = SyncService._();

  // Config comes from the project .env via --dart-define-from-file
  // (see .env.example). None of these are secrets: the base URL is
  // public, and the rest are secure-storage key names, not values.
  // The actual tokens live in flutter_secure_storage.
  static const _baseUrl = String.fromEnvironment('SYNC_BASE_URL');
  static const _emailKey = String.fromEnvironment('SYNC_EMAIL_KEY');
  static const _refreshKey = String.fromEnvironment('SYNC_REFRESH_KEY');
  static const _versionKey = String.fromEnvironment('SYNC_VERSION_KEY');
  static const _lastSyncKey = String.fromEnvironment('SYNC_LAST_SYNC_KEY');
  static const _blobHashKey = String.fromEnvironment('SYNC_BLOB_HASH_KEY');

  final _storage = const FlutterSecureStorage();
  final _vault = VaultLocalDataSource();

  String? _accessToken;
  bool _syncing = false;

  Future<SyncAccount?> account() async {
    final email = await _storage.read(key: _emailKey);
    final refresh = await _storage.read(key: _refreshKey);
    if (email == null || refresh == null) return null;
    final version = int.tryParse(await _storage.read(key: _versionKey) ?? '');
    final lastSync = int.tryParse(await _storage.read(key: _lastSyncKey) ?? '');
    return SyncAccount(
      email: email,
      lastVersion: version ?? 0,
      lastSyncedAt: lastSync == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(lastSync),
    );
  }

  Future<bool> get isSignedIn async => await account() != null;

  Future<SyncOutcome> register(String email, String masterPassword) =>
      _authenticate('/v1/register', email, masterPassword);

  Future<SyncOutcome> signIn(String email, String masterPassword) =>
      _authenticate('/v1/login', email, masterPassword);

  /// Updates the sync sign-in key after a master-password change.
  /// Returns false when not signed in to sync. Throws [SyncException]
  /// when the server update fails, so the caller can abort the local
  /// password change and keep local and server credentials in step.
  Future<bool> changeAuthKey({
    required String currentPassword,
    required String newPassword,
  }) async {
    final account = await this.account();
    if (account == null) return false;
    final currentAuthKey = await rust.deriveAuthKey(
      email: account.email,
      masterPassword: currentPassword,
    );
    final newAuthKey = await rust.deriveAuthKey(
      email: account.email,
      masterPassword: newPassword,
    );
    try {
      final response = await _request(
        'POST',
        '/v1/change-auth',
        body: {'currentAuthKey': currentAuthKey, 'newAuthKey': newAuthKey},
      );
      await _storeSession(account.email, response);
    } on SyncException {
      // Recovery: the server may already be on the new password while
      // the local vault is still on the old one (an earlier build pulled
      // the old server vault over the re-wrapped local file). If signing
      // in with the new password works, the server is already correct.
      final response = await _request(
        'POST',
        '/v1/login',
        body: {'email': account.email, 'authKey': newAuthKey},
        authenticated: false,
      );
      await _storeSession(account.email, response);
    }
    return true;
  }

  Future<SyncOutcome> _authenticate(
    String path,
    String email,
    String masterPassword,
  ) async {
    final normalized = email.trim().toLowerCase();
    final authKey = await rust.deriveAuthKey(
      email: normalized,
      masterPassword: masterPassword,
    );
    final response = await _request(
      'POST',
      path,
      body: {'email': normalized, 'authKey': authKey},
      authenticated: false,
    );
    await _storeSession(normalized, response);
    return syncNow(masterPassword: masterPassword);
  }

  /// Fresh-install restore: sign in, download the encrypted vault,
  /// write it locally, and unlock it with the same master password.
  Future<void> restore(String email, String masterPassword) async {
    final normalized = email.trim().toLowerCase();
    final authKey = await rust.deriveAuthKey(
      email: normalized,
      masterPassword: masterPassword,
    );
    final response = await _request(
      'POST',
      '/v1/login',
      body: {'email': normalized, 'authKey': authKey},
      authenticated: false,
    );
    await _storeSession(normalized, response);
    final remote = await _getRemoteVault();
    final blob = remote.blob;
    if (blob == null) {
      await signOut();
      throw const SyncException('No synced vault found for this account yet.');
    }
    await _vault.writeVaultBlob(blob);
    await _recordSynced(remote.version, blob);
    await _vault.unlockVault(masterPassword);
  }

  /// Deletes the sync account and every server copy of the vault.
  /// The local vault on this device is not touched.
  Future<void> deleteAccount(String masterPassword) async {
    final account = await this.account();
    if (account == null) {
      throw const SyncException('Sign in to sync first.');
    }
    final authKey = await rust.deriveAuthKey(
      email: account.email,
      masterPassword: masterPassword,
    );
    await _request('DELETE', '/v1/account', body: {'authKey': authKey});
    _accessToken = null;
    for (final key in [
      _emailKey,
      _refreshKey,
      _versionKey,
      _lastSyncKey,
      _blobHashKey,
    ]) {
      await _storage.delete(key: key);
    }
  }

  /// Server-kept encrypted vault versions, newest first.
  Future<List<VaultVersion>> listVersions() async {
    final response = await _request('GET', '/v1/vault/versions');
    final versions = response['versions'] as List<dynamic>? ?? const [];
    return [
      for (final entry in versions)
        VaultVersion(
          version: (entry as Map<String, dynamic>)['version'] as int,
          updatedAt: DateTime.fromMillisecondsSinceEpoch(
            (entry['updatedAt'] as int) * 1000,
          ),
        ),
    ];
  }

  /// Replaces the local vault with an older server version and unlocks
  /// it. The current local blob is kept in memory and restored if the
  /// older version does not open with the entered password (for example
  /// it predates a master-password change), so a failed restore never
  /// loses the current vault. The restored vault is then pushed as the
  /// newest version so other devices converge on it.
  Future<void> restoreVersion(int version, String masterPassword) async {
    final response = await _request('GET', '/v1/vault?version=$version');
    final blob = response['blob'] as String?;
    if (blob == null) {
      throw const SyncException('That version is no longer available.');
    }
    final backup = await _vault.readVaultBlob();
    await _vault.writeVaultBlob(blob);
    try {
      await _vault.unlockVault(masterPassword);
    } catch (_) {
      await _vault.writeVaultBlob(backup);
      try {
        await _vault.unlockVault(masterPassword);
      } catch (_) {
        // Entered password opens neither; leave vault locked as found.
      }
      throw const SyncException(
        'That version does not open with this master password. '
        'Your current vault was kept.',
      );
    }
    final account = await this.account();
    await _recordSynced(account?.lastVersion ?? version, blob);
    await syncNow(masterPassword: masterPassword);
  }

  Future<void> signOut() async {
    _accessToken = null;
    // Keep email, last synced version, and blob hash. Deleting them made
    // the next sign-in look like a fresh device (lastVersion 0), so sync
    // pulled the server copy over a locally changed vault, e.g. after a
    // master-password change that had not been pushed yet.
    await _storage.delete(key: _refreshKey);
  }

  /// Clears the session and all remembered sync state. Used after a
  /// vault import, where the remembered version/hash belong to the
  /// replaced vault and must not drive the next sync.
  Future<void> forgetSyncState() async {
    _accessToken = null;
    for (final key in [
      _emailKey,
      _refreshKey,
      _versionKey,
      _lastSyncKey,
      _blobHashKey,
    ]) {
      await _storage.delete(key: key);
    }
  }

  /// Fire-and-forget sync after entry changes. Never prompts and never
  /// throws; returns null when signed out or sync failed (e.g. offline).
  Future<SyncOutcome?> autoSync() async {
    try {
      if (!await isSignedIn) return null;
      return await syncNow();
    } catch (_) {
      return null;
    }
  }

  Future<SyncOutcome> syncNow({String? masterPassword}) async {
    if (_syncing) return SyncOutcome.upToDate;
    _syncing = true;
    try {
      final account = await this.account();
      if (account == null) {
        throw const SyncException('Sign in to sync first.');
      }
      final remote = await _getRemoteVault();
      final localExists = await _vault.vaultExists();

      if (remote.version == 0) {
        if (!localExists) return SyncOutcome.upToDate;
        return await _push(baseVersion: 0);
      }
      if (remote.version > account.lastVersion) {
        return await _pull(remote, masterPassword: masterPassword);
      }
      if (!localExists) {
        return await _pull(remote, masterPassword: masterPassword);
      }
      final blob = await _vault.readVaultBlob();
      final knownHash = await _storage.read(key: _blobHashKey);
      if (knownHash == _hash(blob) && remote.version == account.lastVersion) {
        return SyncOutcome.upToDate;
      }
      try {
        return await _push(baseVersion: account.lastVersion, blob: blob);
      } on _ConflictException {
        final fresh = await _getRemoteVault();
        return await _pull(fresh, masterPassword: masterPassword);
      }
    } finally {
      _syncing = false;
    }
  }

  Future<SyncOutcome> _push({required int baseVersion, String? blob}) async {
    final contents = blob ?? await _vault.readVaultBlob();
    final Map<String, dynamic> response;
    try {
      response = await _request(
        'PUT',
        '/v1/vault',
        body: {'baseVersion': baseVersion, 'blob': contents},
      );
    } on SyncException catch (error) {
      if (error.message.contains('another device')) {
        throw const _ConflictException();
      }
      rethrow;
    }
    await _recordSynced(response['version'] as int, contents);
    return SyncOutcome.pushed;
  }

  Future<SyncOutcome> _pull(
    _RemoteVault remote, {
    String? masterPassword,
  }) async {
    final blob = remote.blob;
    if (blob == null) return SyncOutcome.upToDate;
    // Validates in Rust before replacing; throws on a bad blob.
    await _vault.writeVaultBlob(blob);
    await _recordSynced(remote.version, blob);
    if (masterPassword != null) {
      try {
        await _vault.unlockVault(masterPassword);
        return SyncOutcome.pulled;
      } catch (_) {
        // The pulled vault opens with a different password than the
        // one entered, so the biometric-stored copy is stale too.
        await BiometricUnlock.disable();
        return SyncOutcome.pulledNeedsUnlock;
      }
    }
    return SyncOutcome.pulledNeedsUnlock;
  }

  Future<_RemoteVault> _getRemoteVault() async {
    final response = await _request('GET', '/v1/vault');
    return _RemoteVault(
      version: response['version'] as int? ?? 0,
      blob: response['blob'] as String?,
    );
  }

  Future<void> _storeSession(
    String email,
    Map<String, dynamic> response,
  ) async {
    _accessToken = response['accessToken'] as String?;
    final previousEmail = await _storage.read(key: _emailKey);
    if (previousEmail != null && previousEmail != email) {
      // Different account: the remembered version/hash belong to the
      // previous account and must not carry over.
      for (final key in [_versionKey, _lastSyncKey, _blobHashKey]) {
        await _storage.delete(key: key);
      }
    }
    await _storage.write(key: _emailKey, value: email);
    await _storage.write(
      key: _refreshKey,
      value: response['refreshToken'] as String?,
    );
  }

  Future<void> _recordSynced(int version, String blob) async {
    await _storage.write(key: _versionKey, value: '$version');
    await _storage.write(
      key: _lastSyncKey,
      value: '${DateTime.now().millisecondsSinceEpoch}',
    );
    await _storage.write(key: _blobHashKey, value: _hash(blob));
  }

  /// FNV-1a, only to tell whether the local file changed since the
  /// last sync. Not a security boundary.
  String _hash(String value) {
    var hash = 0xcbf29ce484222325;
    for (final unit in value.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return hash.toRadixString(16);
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
    bool isRetry = false,
  }) async {
    if (authenticated && _accessToken == null) {
      await _refreshAccessToken();
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.openUrl(method, Uri.parse('$_baseUrl$path'));
      request.headers.contentType = ContentType.json;
      if (authenticated && _accessToken != null) {
        request.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer $_accessToken',
        );
      }
      if (body != null) request.write(jsonEncode(body));
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      final text = await response.transform(utf8.decoder).join();
      final decoded = text.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(text) as Map<String, dynamic>;
      if (response.statusCode == 401 && authenticated && !isRetry) {
        _accessToken = null;
        await _refreshAccessToken();
        return await _request(
          method,
          path,
          body: body,
          authenticated: authenticated,
          isRetry: true,
        );
      }
      if (response.statusCode >= 400) {
        throw SyncException(
          decoded['error'] as String? ?? 'Sync failed. Try again.',
        );
      }
      return decoded;
    } on SocketException {
      throw const SyncException('No connection. Check your internet.');
    } on TimeoutException {
      throw const SyncException('Sync timed out. Try again.');
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _refreshAccessToken() async {
    final refreshToken = await _storage.read(key: _refreshKey);
    if (refreshToken == null) {
      throw const SyncException('Session expired. Sign in again.');
    }
    final Map<String, dynamic> response;
    try {
      response = await _request(
        'POST',
        '/v1/refresh',
        body: {'refreshToken': refreshToken},
        authenticated: false,
      );
    } on SyncException {
      await signOut();
      throw const SyncException('Session expired. Sign in again.');
    }
    _accessToken = response['accessToken'] as String?;
    // Refresh tokens rotate: always store the replacement.
    await _storage.write(
      key: _refreshKey,
      value: response['refreshToken'] as String?,
    );
  }
}

class _RemoteVault {
  const _RemoteVault({required this.version, this.blob});

  final int version;
  final String? blob;
}

class _ConflictException implements Exception {
  const _ConflictException();
}
