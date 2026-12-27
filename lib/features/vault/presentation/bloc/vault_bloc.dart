import 'package:equatable/equatable.dart';

import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shieldx/features/sync/data/sync_service.dart';
import 'package:shieldx/features/vault/domain/entities/vault_entry.dart';
import 'package:shieldx/features/vault/domain/repositories/vault_repository.dart';

part 'vault_event.dart';
part 'vault_state.dart';

class VaultBloc extends Bloc<VaultEvent, VaultState> {
  VaultBloc(this._repository) : super(const VaultLoading()) {
    on<VaultStarted>(_onStarted);
    on<VaultCreateSubmitted>(_onCreateSubmitted);
    on<VaultUnlockSubmitted>(_onUnlockSubmitted);
    on<VaultLockRequested>(_onLockRequested);
    on<VaultEntryAdded>(_onEntryAdded);
    on<VaultEntryUpdated>(_onEntryUpdated);
    on<VaultEntryDeleted>(_onEntryDeleted);
    on<VaultEntryOpened>(_onEntryOpened);
    on<VaultEntryClosed>(_onEntryClosed);
    on<VaultFavouriteToggled>(_onFavouriteToggled);
    on<VaultEntriesReloadRequested>(_onEntriesReloadRequested);
  }

  final VaultRepository _repository;

  Future<void> _onStarted(VaultStarted event, Emitter<VaultState> emit) async {
    final exists = await _repository.vaultExists();
    emit(VaultLocked(exists: exists));
  }

  Future<void> _onCreateSubmitted(
    VaultCreateSubmitted event,
    Emitter<VaultState> emit,
  ) async {
    emit(const VaultLocked(exists: false, busy: true));
    try {
      await _repository.createVault(event.masterPassword);
      emit(VaultUnlocked(entries: await _repository.listEntries()));
    } catch (_) {
      emit(
        const VaultLocked(
          exists: false,
          error: 'Could not create the vault. Try again.',
        ),
      );
    }
  }

  Future<void> _onUnlockSubmitted(
    VaultUnlockSubmitted event,
    Emitter<VaultState> emit,
  ) async {
    emit(const VaultLocked(exists: true, busy: true));
    try {
      await _repository.unlockVault(event.masterPassword);
      // Pull newer synced vault before showing entries. Offline or
      // signed-out sync must never block unlocking.
      try {
        if (await SyncService.instance.isSignedIn) {
          await SyncService.instance
              .syncNow(masterPassword: event.masterPassword)
              .timeout(const Duration(seconds: 15));
        }
      } catch (_) {}
      emit(VaultUnlocked(entries: await _repository.listEntries()));
    } catch (_) {
      emit(
        const VaultLocked(
          exists: true,
          error: 'Wrong master password, or the vault file is damaged.',
        ),
      );
    }
  }

  Future<void> _onLockRequested(
    VaultLockRequested event,
    Emitter<VaultState> emit,
  ) async {
    await _repository.lockVault();
    // Re-check instead of assuming: after account deletion the vault
    // file is gone and the gate must offer create/restore again.
    emit(VaultLocked(exists: await _repository.vaultExists()));
  }

  Future<void> _onEntryAdded(
    VaultEntryAdded event,
    Emitter<VaultState> emit,
  ) async {
    final current = state;
    if (current is! VaultUnlocked) return;
    await _repository.addEntry(event.entry);
    _autoSync();
    emit(current.copyWith(entries: await _repository.listEntries()));
  }

  Future<void> _onEntryUpdated(
    VaultEntryUpdated event,
    Emitter<VaultState> emit,
  ) async {
    final current = state;
    if (current is! VaultUnlocked) return;
    await _repository.updateEntry(event.id, event.entry);
    _autoSync();
    emit(
      current.copyWith(
        entries: await _repository.listEntries(),
        selectedEntry: await _repository.getEntry(event.id),
      ),
    );
  }

  Future<void> _onEntryDeleted(
    VaultEntryDeleted event,
    Emitter<VaultState> emit,
  ) async {
    final current = state;
    if (current is! VaultUnlocked) return;
    await _repository.deleteEntry(event.id);
    _autoSync();
    emit(
      current.copyWith(
        entries: await _repository.listEntries(),
        clearSelectedEntry: true,
      ),
    );
  }

  Future<void> _onEntryOpened(
    VaultEntryOpened event,
    Emitter<VaultState> emit,
  ) async {
    final current = state;
    if (current is! VaultUnlocked) return;
    final entry = await _repository.getEntry(event.id);
    emit(current.copyWith(selectedEntry: entry));
  }

  Future<void> _onFavouriteToggled(
    VaultFavouriteToggled event,
    Emitter<VaultState> emit,
  ) async {
    final current = state;
    if (current is! VaultUnlocked) return;
    await _repository.setFavourite(event.id, event.favourite);
    _autoSync();
    emit(
      current.copyWith(
        entries: await _repository.listEntries(),
        selectedEntry: current.selectedEntry?.id == event.id
            ? await _repository.getEntry(event.id)
            : current.selectedEntry,
      ),
    );
  }

  /// Fire-and-forget push after a mutation. If another device had a
  /// newer vault, the pull replaced the file, so lock to reload it.
  void _autoSync() {
    unawaited(
      SyncService.instance.autoSync().then((outcome) {
        if (outcome == SyncOutcome.pulledNeedsUnlock &&
            state is VaultUnlocked) {
          add(const VaultLockRequested());
        }
      }),
    );
  }

  Future<void> _onEntriesReloadRequested(
    VaultEntriesReloadRequested event,
    Emitter<VaultState> emit,
  ) async {
    final current = state;
    if (current is! VaultUnlocked) return;
    emit(current.copyWith(entries: await _repository.listEntries()));
  }

  void _onEntryClosed(VaultEntryClosed event, Emitter<VaultState> emit) {
    final current = state;
    if (current is! VaultUnlocked) return;
    emit(current.copyWith(clearSelectedEntry: true));
  }
}
