part of 'vault_bloc.dart';

sealed class VaultState extends Equatable {
  const VaultState();

  @override
  List<Object?> get props => [];
}

final class VaultLoading extends VaultState {
  const VaultLoading();
}

final class VaultLocked extends VaultState {
  const VaultLocked({required this.exists, this.error, this.busy = false});

  final bool exists;
  final String? error;
  final bool busy;

  @override
  List<Object?> get props => [exists, error, busy];
}

final class VaultUnlocked extends VaultState {
  const VaultUnlocked({required this.entries, this.selectedEntry});

  final List<VaultEntrySummary> entries;
  final VaultEntryDetails? selectedEntry;

  VaultUnlocked copyWith({
    List<VaultEntrySummary>? entries,
    VaultEntryDetails? selectedEntry,
    bool clearSelectedEntry = false,
  }) {
    return VaultUnlocked(
      entries: entries ?? this.entries,
      selectedEntry: clearSelectedEntry
          ? null
          : selectedEntry ?? this.selectedEntry,
    );
  }

  @override
  List<Object?> get props => [entries, selectedEntry];
}
