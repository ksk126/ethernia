import 'package:go_router/go_router.dart';

import '../features/academy/academy_prologue_screen.dart';
import '../features/character_creation/character_creation_screen.dart';
import '../features/chronicle/chronicle_screen.dart';
import '../features/title/title_screen.dart';
import '../features/yearly_progress/yearly_progress_screen.dart';

class AppRouter {
  static const String titlePath = '/';
  static const String characterCreationPath = '/character-creation';
  static const String academyPath = '/academy';
  static const String yearlyProgressPath = '/yearly-progress';
  static const String chroniclePath = '/chronicle';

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
      GoRoute(
        path: academyPath,
        builder: (context, state) => const AcademyPrologueScreen(),
      ),
      GoRoute(
        path: yearlyProgressPath,
        builder: (context, state) => const YearlyProgressScreen(),
      ),
      GoRoute(
        path: chroniclePath,
        builder: (context, state) => const ChronicleScreen(),
      ),
    ],
  );
}
