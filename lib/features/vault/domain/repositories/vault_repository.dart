import 'package:shieldx/features/vault/domain/entities/vault_entry.dart';

abstract interface class VaultRepository {
  Future<bool> vaultExists();
  Future<void> createVault(String masterPassword);
  Future<void> unlockVault(String masterPassword);
  Future<void> lockVault();
  Future<List<VaultEntrySummary>> listEntries();
  Future<VaultEntryDetails> getEntry(String id);
  Future<void> addEntry(NewVaultEntry entry);
  Future<void> deleteEntry(String id);
}
