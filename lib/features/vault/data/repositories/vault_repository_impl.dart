import 'package:shieldx/features/vault/data/datasources/vault_local_data_source.dart';
import 'package:shieldx/features/vault/domain/entities/vault_entry.dart';
import 'package:shieldx/features/vault/domain/repositories/vault_repository.dart';

class VaultRepositoryImpl implements VaultRepository {
  const VaultRepositoryImpl(this._dataSource);

  final VaultLocalDataSource _dataSource;

  @override
  Future<bool> vaultExists() => _dataSource.vaultExists();

  @override
  Future<void> createVault(String masterPassword) =>
      _dataSource.createVault(masterPassword);

  @override
  Future<void> unlockVault(String masterPassword) =>
      _dataSource.unlockVault(masterPassword);

  @override
  Future<void> lockVault() => _dataSource.lockVault();

  @override
  Future<List<VaultEntrySummary>> listEntries() => _dataSource.listEntries();

  @override
  Future<VaultEntryDetails> getEntry(String id) => _dataSource.getEntry(id);

  @override
  Future<void> addEntry(NewVaultEntry entry) => _dataSource.addEntry(entry);

  @override
  Future<void> updateEntry(String id, NewVaultEntry entry) =>
      _dataSource.updateEntry(id, entry);

  @override
  Future<void> deleteEntry(String id) => _dataSource.deleteEntry(id);

  @override
  Future<void> setFavourite(String id, bool favourite) =>
      _dataSource.setFavourite(id, favourite);
}
