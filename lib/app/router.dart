import 'package:go_router/go_router.dart';

import '../domain/services/run_ending_service.dart';
import '../features/academy/academy_prologue_screen.dart';
import '../features/archive/archive_screen.dart';
import '../features/character_creation/character_creation_screen.dart';
import '../features/chronicle/chronicle_screen.dart';
import '../features/codex/codex_screen.dart';
import '../features/reincarnation/reincarnation_screen.dart';
import '../features/reincarnation/reincarnation_shop_screen.dart';
import '../features/run_summary/run_summary_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/title/title_screen.dart';
import '../features/yearly_progress/yearly_progress_screen.dart';

class AppRouter {
  static const String titlePath = '/';
  static const String characterCreationPath = '/character-creation';
  static const String academyPath = '/academy';
  static const String yearlyProgressPath = '/yearly-progress';
  static const String chroniclePath = '/chronicle';
  static const String codexPath = '/codex';
  static const String archivePath = '/archive';
  static const String runSummaryPath = '/run-summary';
  static const String reincarnationPath = '/reincarnation';
  static const String reincarnationShopPath = '/reincarnation-shop';
  static const String settingsPath = '/settings';

  static final GoRouter router = createRouter();

  static GoRouter createRouter({String initialLocation = titlePath}) => GoRouter(
    initialLocation: initialLocation,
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
      GoRoute(
        path: codexPath,
        builder: (context, state) => const CodexScreen(),
      ),
      GoRoute(
        path: archivePath,
        builder: (context, state) => const ArchiveScreen(),
      ),
      GoRoute(
        path: runSummaryPath,
        builder: (context, state) =>
            RunSummaryScreen(result: state.extra as RunEndingResult?),
      ),
      GoRoute(
        path: reincarnationPath,
        builder: (context, state) =>
            ReincarnationScreen(previousCharacterId: state.extra as String?),
      ),
      GoRoute(
        path: reincarnationShopPath,
        builder: (context, state) => const ReincarnationShopScreen(),
      ),
      GoRoute(
        path: settingsPath,
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
}
