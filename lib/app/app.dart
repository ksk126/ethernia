import 'package:flutter/material.dart';

import '../domain/config/game_config.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class EtherniaApp extends StatelessWidget {
  const EtherniaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: GameConfig.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      routerConfig: AppRouter.router,
    );
  }
}
