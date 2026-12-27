import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/theme/app_theme.dart';
import 'package:shieldx/features/vault/data/datasources/vault_local_data_source.dart';
import 'package:shieldx/features/vault/data/repositories/vault_repository_impl.dart';
import 'package:shieldx/features/vault/domain/repositories/vault_repository.dart';
import 'package:shieldx/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:shieldx/core/router/app_router.dart';

class ShieldXApp extends StatefulWidget {
  const ShieldXApp({super.key});

  @override
  State<ShieldXApp> createState() => _ShieldXAppState();
}

class _ShieldXAppState extends State<ShieldXApp> {
  final _router = createAppRouter();

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<VaultRepository>(
      create: (_) => VaultRepositoryImpl(VaultLocalDataSource()),
      child: BlocProvider(
        create: (context) =>
            VaultBloc(context.read<VaultRepository>())
              ..add(const VaultStarted()),
        child: MaterialApp.router(
          routerConfig: _router,
          scrollBehavior: const MaterialScrollBehavior().copyWith(
            dragDevices: {
              PointerDeviceKind.touch,
              PointerDeviceKind.mouse,
              PointerDeviceKind.trackpad,
              PointerDeviceKind.stylus,
            },
          ),
          title: 'ShieldX',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ThemeMode.light,
        ),
      ),
    );
  }
}
