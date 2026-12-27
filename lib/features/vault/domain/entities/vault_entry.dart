import 'package:equatable/equatable.dart';

const vaultCategories = [
  'Personal',
  'Work',
  'Finance',
  'Social',
  'Shopping',
  'Other',
];

class VaultEntrySummary extends Equatable {
  const VaultEntrySummary({
    required this.id,
    required this.title,
    required this.username,
    required this.url,
    this.category = '',
    this.favourite = false,
    this.hasTotp = false,
    this.hasPassword = false,
  });

  final String id;
  final String title;
  final String username;
  final String url;
  final String category;
  final bool favourite;
  final bool hasTotp;
  final bool hasPassword;

  bool get isTotpOnly => hasTotp && !hasPassword;

  @override
  List<Object?> get props => [
    id,
    title,
    username,
    url,
    category,
    favourite,
    hasTotp,
    hasPassword,
  ];
}

class VaultEntryDetails extends Equatable {
  const VaultEntryDetails({
    required this.id,
    required this.title,
    required this.username,
    required this.password,
    required this.url,
    required this.notes,
    this.category = '',
    this.favourite = false,
    this.totpSecret = '',
  });

  final String id;
  final String title;
  final String username;
  final String password;
  final String url;
  final String notes;
  final String category;
  final bool favourite;
  final String totpSecret;

  @override
  List<Object?> get props => [
    id,
    title,
    username,
    password,
    url,
    notes,
    category,
    favourite,
    totpSecret,
  ];
}

class NewVaultEntry extends Equatable {
  const NewVaultEntry({
    required this.title,
    required this.username,
    required this.password,
    required this.url,
    required this.notes,
    this.category = '',
    this.favourite = false,
    this.totpSecret = '',
  });

  final String title;
  final String username;
  final String password;
  final String url;
  final String notes;
  final String category;
  final bool favourite;
  final String totpSecret;

  @override
  List<Object?> get props => [
    title,
    username,
    password,
    url,
    notes,
    category,
    favourite,
    totpSecret,
  ];
}
