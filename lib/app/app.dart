import 'package:flutter/material.dart';

import 'router.dart';
import 'theme/app_theme.dart';

class EterniaApp extends StatelessWidget {
  const EterniaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Eternia Chronicles',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      routerConfig: AppRouter.router,
    );
  }
}