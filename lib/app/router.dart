
import 'package:go_router/go_router.dart';

import '../features/title/title_screen.dart';

class AppRouter {
  static final GoRouter router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const TitleScreen(),
      ),
    ],
  );
}
