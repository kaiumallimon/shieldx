import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/router/app_router.dart';
import 'package:shieldx/core/theme/app_theme.dart';
import 'package:shieldx/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:shieldx/features/vault/data/datasources/vault_local_data_source.dart';
import 'package:shieldx/features/vault/data/repositories/vault_repository_impl.dart';
import 'package:shieldx/features/vault/domain/repositories/vault_repository.dart';
import 'package:shieldx/features/vault/presentation/bloc/vault_bloc.dart';

class ShieldXApp extends StatefulWidget {
  const ShieldXApp({super.key, this.initialSettings = const SettingsState()});

  final SettingsState initialSettings;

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
      child: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => SettingsCubit(widget.initialSettings)),
          BlocProvider(
            create: (context) =>
                VaultBloc(context.read<VaultRepository>())
                  ..add(const VaultStarted()),
          ),
        ],
        child: BlocBuilder<SettingsCubit, SettingsState>(
          buildWhen: (previous, current) =>
              previous.themeMode != current.themeMode,
          builder: (context, settings) {
            return MaterialApp.router(
              routerConfig: _router,
              scrollBehavior: const _BouncingScrollBehavior().copyWith(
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
              themeMode: settings.themeMode,
              builder: (context, child) =>
                  _AutoLock(child: child ?? const SizedBox.shrink()),
            );
          },
        ),
      ),
    );
  }
}

/// Locks the vault after inactivity or when the app is backgrounded,
/// according to settings. Any pointer activity resets the timer.
class _AutoLock extends StatefulWidget {
  const _AutoLock({required this.child});

  final Widget child;

  @override
  State<_AutoLock> createState() => _AutoLockState();
}

class _AutoLockState extends State<_AutoLock> with WidgetsBindingObserver {
  Timer? _timer;
  DateTime _lastRestart = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restart();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  void _restart() {
    final now = DateTime.now();
    if (now.difference(_lastRestart).inSeconds < 5) return;
    _lastRestart = now;
    _timer?.cancel();
    final minutes = context.read<SettingsCubit>().state.autoLockMinutes;
    if (minutes <= 0) return;
    _timer = Timer(Duration(minutes: minutes), _lock);
  }

  void _lock() {
    if (!mounted) return;
    if (context.read<VaultBloc>().state is VaultUnlocked) {
      context.read<VaultBloc>().add(const VaultLockRequested());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (context.read<SettingsCubit>().state.lockOnBackground) {
        _lock();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<SettingsCubit, SettingsState>(
          listenWhen: (previous, current) =>
              previous.autoLockMinutes != current.autoLockMinutes,
          listener: (context, state) => _restart(),
        ),
        BlocListener<VaultBloc, VaultState>(
          listenWhen: (previous, current) => current is VaultUnlocked,
          listener: (context, state) => _restart(),
        ),
      ],
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _restart(),
        onPointerMove: (_) => _restart(),
        child: widget.child,
      ),
    );
  }
}

/// Bouncing physics everywhere, keeping mouse/trackpad drag scrolling.
class _BouncingScrollBehavior extends MaterialScrollBehavior {
  const _BouncingScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  }
}
