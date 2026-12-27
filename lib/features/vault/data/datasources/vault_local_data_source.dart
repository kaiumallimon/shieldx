import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shieldx/features/vault/domain/entities/vault_entry.dart';
import 'package:shieldx/src/rust/api/vault_api.dart' as rust;

class VaultLocalDataSource {
  String? _cachedPath;

  Future<String> get _path async {
    final cached = _cachedPath;
    if (cached != null) return cached;
    final directory = await getApplicationSupportDirectory();
    return _cachedPath =
        '${directory.path}${Platform.pathSeparator}shieldx.vault.json';
  }

  Future<bool> vaultExists() async => rust.vaultExists(path: await _path);

  Future<void> createVault(String masterPassword) async {
    await rust.createVault(path: await _path, masterPassword: masterPassword);
  }

  Future<void> unlockVault(String masterPassword) async {
    await rust.unlockVault(path: await _path, masterPassword: masterPassword);
  }

  Future<void> lockVault() => rust.lockVault();

  Future<List<VaultEntrySummary>> listEntries() async {
    final entries = await rust.listEntries();
    return entries
        .map(
          (entry) => VaultEntrySummary(
            id: entry.id,
            title: entry.title,
            username: entry.username,
            url: entry.url,
            category: entry.category,
            favourite: entry.favourite,
            hasTotp: entry.hasTotp,
            hasPassword: entry.hasPassword,
          ),
        )
        .toList();
  }

  Future<VaultEntryDetails> getEntry(String id) async {
    final entry = await rust.getEntry(id: id);
    return VaultEntryDetails(
      id: entry.id,
      title: entry.title,
      username: entry.username,
      password: entry.password,
      url: entry.url,
      notes: entry.notes,
      category: entry.category,
      favourite: entry.favourite,
      totpSecret: entry.totpSecret,
    );
  }

  Future<void> addEntry(NewVaultEntry entry) async {
    await rust.addEntry(
      path: await _path,
      title: entry.title,
      username: entry.username,
      password: entry.password,
      url: entry.url,
      notes: entry.notes,
      category: entry.category,
      favourite: entry.favourite,
      totpSecret: entry.totpSecret,
    );
  }

  Future<void> updateEntry(String id, NewVaultEntry entry) async {
    await rust.updateEntry(
      path: await _path,
      id: id,
      title: entry.title,
      username: entry.username,
      password: entry.password,
      url: entry.url,
      notes: entry.notes,
      category: entry.category,
      favourite: entry.favourite,
      totpSecret: entry.totpSecret,
    );
  }

  Future<void> deleteEntry(String id) async {
    await rust.deleteEntry(path: await _path, id: id);
  }

  Future<void> setFavourite(String id, bool favourite) async {
    await rust.setFavourite(path: await _path, id: id, favourite: favourite);
  }
}
