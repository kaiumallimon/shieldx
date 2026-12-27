import 'package:equatable/equatable.dart';

class VaultEntrySummary extends Equatable {
  const VaultEntrySummary({
    required this.id,
    required this.title,
    required this.username,
    required this.url,
  });

  final String id;
  final String title;
  final String username;
  final String url;

  @override
  List<Object?> get props => [id, title, username, url];
}

class VaultEntryDetails extends Equatable {
  const VaultEntryDetails({
    required this.id,
    required this.title,
    required this.username,
    required this.password,
    required this.url,
    required this.notes,
  });

  final String id;
  final String title;
  final String username;
  final String password;
  final String url;
  final String notes;

  @override
  List<Object?> get props => [id, title, username, password, url, notes];
}

class NewVaultEntry extends Equatable {
  const NewVaultEntry({
    required this.title,
    required this.username,
    required this.password,
    required this.url,
    required this.notes,
  });

  final String title;
  final String username;
  final String password;
  final String url;
  final String notes;

  @override
  List<Object?> get props => [title, username, password, url, notes];
}
