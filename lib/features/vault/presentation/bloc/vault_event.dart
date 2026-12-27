part of 'vault_bloc.dart';

sealed class VaultEvent extends Equatable {
  const VaultEvent();

  @override
  List<Object?> get props => [];
}

final class VaultStarted extends VaultEvent {
  const VaultStarted();
}

final class VaultCreateSubmitted extends VaultEvent {
  const VaultCreateSubmitted(this.masterPassword);

  final String masterPassword;

  @override
  List<Object?> get props => [masterPassword];
}

final class VaultUnlockSubmitted extends VaultEvent {
  const VaultUnlockSubmitted(this.masterPassword);

  final String masterPassword;

  @override
  List<Object?> get props => [masterPassword];
}

final class VaultLockRequested extends VaultEvent {
  const VaultLockRequested();
}

final class VaultEntryAdded extends VaultEvent {
  const VaultEntryAdded(this.entry);

  final NewVaultEntry entry;

  @override
  List<Object?> get props => [entry];
}

final class VaultEntryDeleted extends VaultEvent {
  const VaultEntryDeleted(this.id);

  final String id;

  @override
  List<Object?> get props => [id];
}

final class VaultEntryOpened extends VaultEvent {
  const VaultEntryOpened(this.id);

  final String id;

  @override
  List<Object?> get props => [id];
}

final class VaultEntryClosed extends VaultEvent {
  const VaultEntryClosed();
}

final class VaultFavouriteToggled extends VaultEvent {
  const VaultFavouriteToggled(this.id, this.favourite);

  final String id;
  final bool favourite;

  @override
  List<Object?> get props => [id, favourite];
}

final class VaultEntryUpdated extends VaultEvent {
  const VaultEntryUpdated(this.id, this.entry);

  final String id;
  final NewVaultEntry entry;

  @override
  List<Object?> get props => [id, entry];
}

final class VaultEntriesReloadRequested extends VaultEvent {
  const VaultEntriesReloadRequested();
}
