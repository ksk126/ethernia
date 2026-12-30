import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../domain/config/game_config.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class EtherniaApp extends StatelessWidget {
  const EtherniaApp({super.key, this.routerConfig});

  final GoRouter? routerConfig;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: GameConfig.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      routerConfig: routerConfig ?? AppRouter.router,
    );
  }
}
