import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/theme/app_theme.dart';
import 'package:shieldx/features/vault/data/datasources/vault_local_data_source.dart';
import 'package:shieldx/features/vault/data/repositories/vault_repository_impl.dart';
import 'package:shieldx/features/vault/domain/repositories/vault_repository.dart';
import 'package:shieldx/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:shieldx/features/vault/presentation/pages/vault_gate_page.dart';

class ShieldXApp extends StatelessWidget {
  const ShieldXApp({super.key});

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<VaultRepository>(
      create: (_) => VaultRepositoryImpl(VaultLocalDataSource()),
      child: BlocProvider(
        create: (context) =>
            VaultBloc(context.read<VaultRepository>())
              ..add(const VaultStarted()),
        child: MaterialApp(
          title: 'ShieldX',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ThemeMode.system,
          home: const VaultGatePage(),
        ),
      ),
    );
  }
}
