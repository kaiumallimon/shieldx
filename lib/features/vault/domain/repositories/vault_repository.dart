import 'package:shieldx/features/vault/domain/entities/vault_entry.dart';

abstract interface class VaultRepository {
  // check if a vault exist or not
  Future<bool> vaultExists();

  // create the vault with master password
  Future<void> createVault(String masterPassword);

  // unlock the vault with master password
  Future<void> unlockVault(String masterPassword);

  // lock the vault
  Future<void> lockVault();

  // get the password entries list
  Future<List<VaultEntrySummary>> listEntries();

  // get a password info
  Future<VaultEntryDetails> getEntry(String id);

  // add a password entry
  Future<void> addEntry(NewVaultEntry entry);

  // update a password entry
  Future<void> updateEntry(String id, NewVaultEntry entry);

  // delete a password entry
  Future<void> deleteEntry(String id);

  // star or unstar a password entry
  Future<void> setFavourite(String id, bool favourite);
}
