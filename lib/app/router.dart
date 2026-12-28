import 'package:go_router/go_router.dart';

import '../features/character_creation/character_creation_screen.dart';
import '../features/title/title_screen.dart';

class AppRouter {
  static const String titlePath = '/';
  static const String characterCreationPath = '/character-creation';

  static final GoRouter router = GoRouter(
    initialLocation: titlePath,
    routes: [
      GoRoute(
        path: titlePath,
        builder: (context, state) => const TitleScreen(),
      ),
      GoRoute(
        path: characterCreationPath,
        builder: (context, state) => const CharacterCreationScreen(),
      ),
    ],
  );
}
