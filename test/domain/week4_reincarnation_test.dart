import 'package:ethernia/data/repositories/local/content_repository.dart';
import 'package:ethernia/data/repositories/local/local_save_repository.dart';
import 'package:ethernia/domain/config/game_config.dart';
import 'package:ethernia/domain/models/account_progress.dart';
import 'package:ethernia/domain/models/character.dart';
import 'package:ethernia/domain/models/stats.dart';
import 'package:ethernia/domain/services/event_scheduler.dart';
import 'package:ethernia/domain/services/random_provider.dart';
import 'package:ethernia/domain/services/reincarnation_service.dart';
import 'package:ethernia/domain/services/run_ending_service.dart';
import 'package:ethernia/domain/services/yearly_progression_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Character _makeRunCharacter({
  String id = 'run_1',
  String name = '리안',
  int age = 18,
  int socialStatus = 3,
  Stats stats = const Stats(
    strength: 12,
    vitality: 12,
    dexterity: 10,
    intelligence: 10,
    wisdom: 10,
  ),
  bool isTopGraduate = false,
  Set<String> flags = const {},
}) {
  return Character(
    id: id,
    name: name,
    raceId: 'human',
    classId: 'warrior',
    age: age,
    academyPhase: AcademyPhase.enrolled,
    stats: stats,
    mainStats: const [StatType.strength, StatType.vitality],
    traitIds: const ['hard_worker'],
    socialStatus: socialStatus,
    isAcademyTopGraduate: isTopGraduate,
    flags: flags,
    createdAt: DateTime.utc(2026, 12, 30),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Reincarnation cumulative roguelike stacking (#29)', () {
    test('stacks permanent bonuses and HP bonus across lives', () {
      const service = ReincarnationService();
      var account = AccountProgress(reincarnationCurrency: 200);

      // 1차 환생: 힘 선택
      account = service.selectReincarnationBonus(
        account: account,
        previousCharacterId: 'run_1',
        selectedStat: StatType.strength,
      );
      expect(account.reincarnationLevel, 1);
      expect(
        account.permanentStatBonuses[StatType.strength],
        closeTo(GameConfig.reincarnationStatBonus, 1e-9),
      );

      // 2차 환생: 지능 선택 -> 힘 보너스가 사라지지 않고 함께 누적됨
      account = service.selectReincarnationBonus(
        account: account,
        previousCharacterId: 'run_2',
        selectedStat: StatType.intelligence,
      );
      expect(account.reincarnationLevel, 2);
      expect(
        account.permanentStatBonuses[StatType.strength],
        closeTo(GameConfig.reincarnationStatBonus, 1e-9),
      );
      expect(
        account.permanentStatBonuses[StatType.intelligence],
        closeTo(GameConfig.reincarnationStatBonus, 1e-9),
      );
      expect(
        service.permanentHpBonusFor(account),
        2 * GameConfig.reincarnationHpBonusPerLevel,
      );
      expect(account.reincarnationHistory.length, 2);

      // 새 인생 시작 시 누적된 보너스가 모두 적용되고 계정에서 유지됨
      final base = _makeRunCharacter(
        id: 'run_3',
        stats: const Stats(
          strength: 10,
          vitality: 10,
          dexterity: 10,
          intelligence: 10,
          wisdom: 10,
        ),
      );
      final applied = service.applyAndConsumeStartPerks(
        character: base,
        account: account,
      );

      expect(
        applied.character.stats.getValue(StatType.strength),
        closeTo(10 + GameConfig.reincarnationStatBonus, 1e-9),
      );
      expect(
        applied.character.stats.getValue(StatType.intelligence),
        closeTo(10 + GameConfig.reincarnationStatBonus, 1e-9),
      );
      expect(applied.account.activeReincarnationBonus, isNull);
      expect(applied.account.reincarnationLevel, 2);

      // 다음 캐릭터도 재환생 없이 동일한 영구 누적 보너스를 계속 유지함
      final secondRun = service.applyAndConsumeStartPerks(
        character: base,
        account: applied.account,
      );
      expect(
        secondRun.character.stats.getValue(StatType.strength),
        closeTo(10 + GameConfig.reincarnationStatBonus, 1e-9),
      );
      expect(
        secondRun.character.stats.getValue(StatType.intelligence),
        closeTo(10 + GameConfig.reincarnationStatBonus, 1e-9),
      );
    });
  });

  group('Academy top-graduate non-stacking (#30)', () {
    test('grants top graduate perk for only one subsequent life', () {
      final progression = YearlyProgressionService(
        scheduler: EventScheduler(randomProvider: RandomProvider(1)),
      );
      const endingService = RunEndingService();
      const reincarnation = ReincarnationService();

      final student = _makeRunCharacter(
        age: GameConfig.academyEndAge,
        stats: const Stats(
          strength: 14,
          vitality: 13,
          dexterity: 12,
          intelligence: 12,
          wisdom: 11,
        ),
      );

      final gradResult = progression.advanceYear(
        character: student,
        eventPool: const [],
        applyAging: false,
      );
      expect(gradResult.graduatedThisYear, isTrue);
      expect(gradResult.character.isAcademyTopGraduate, isTrue);

      final ended = endingService.finalizeRun(
        character: gradResult.character,
        account: AccountProgress.initial(),
        finalStatus: RunStatus.retired,
      );
      expect(ended.account.hasPendingTopGraduatePerk, isTrue);

      final freshChar = _makeRunCharacter(
        id: 'new_life',
        stats: const Stats(
          strength: 10,
          vitality: 10,
          dexterity: 10,
          intelligence: 10,
          wisdom: 10,
        ),
      );
      final applied = reincarnation.applyAndConsumeStartPerks(
        character: freshChar,
        account: ended.account,
      );
      expect(
        applied.character.stats.getValue(StatType.strength),
        closeTo(10 + GameConfig.topGraduateAllStatBonus, 1e-9),
      );
      expect(
        applied.character.flags,
        contains(GameConfig.academyTopGraduatePerkFlag),
      );
      expect(applied.account.hasPendingTopGraduatePerk, isFalse);

      // 수석 졸업 없이 다음 인생을 마치면 특전이 다시 유지되지 않음
      final normalFinish = endingService.finalizeRun(
        character: applied.character.copyWith(isAcademyTopGraduate: false),
        account: applied.account,
        finalStatus: RunStatus.died,
      );
      expect(normalFinish.account.hasPendingTopGraduatePerk, isFalse);
    });
  });

  group('Meta codex unlock across lives (#31)', () {
    test('previous-life codex flag enables meta event in a new run', () async {
      final events = await ContentRepository().loadEvents();
      final metaEvent = events.firstWhere(
        (e) => e.eventId == 'EVT_META_ECHO_021',
      );
      final scheduler = EventScheduler(randomProvider: RandomProvider(1));
      final freshCharacter = _makeRunCharacter(age: 15);

      expect(scheduler.isEligible(freshCharacter, metaEvent), isFalse);
      expect(
        scheduler.isEligible(
          freshCharacter,
          metaEvent,
          accountFlags: const {'codex_history_north_ruin'},
        ),
        isTrue,
      );
    });
  });

  group('Save export and import (#32)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('exports and restores both character and account data cleanly', () async {
      final repo = LocalSaveRepository();
      final character = _makeRunCharacter(name: '백업테스트', age: 21);
      final account = AccountProgress(
        reincarnationCurrency: 150,
        unlockedStoryFlags: const {'codex_history_north_ruin'},
        hasPendingTopGraduatePerk: true,
        totalRuns: 3,
      );

      await repo.saveCurrentCharacter(character);
      await repo.saveAccountProgress(account);

      final exported = await repo.exportSaveJson();
      await repo.clearAll();
      expect(await repo.hasSavedCharacter(), isFalse);
      expect((await repo.loadAccountProgress()).totalRuns, 0);

      final imported = await repo.importSaveJson(exported);
      expect(imported, isTrue);

      final restoredChar = await repo.loadCurrentCharacter();
      final restoredAcc = await repo.loadAccountProgress();
      expect(restoredChar?.name, '백업테스트');
      expect(restoredChar?.age, 21);
      expect(restoredAcc.reincarnationCurrency, 150);
      expect(restoredAcc.hasPendingTopGraduatePerk, isTrue);
      expect(restoredAcc.unlockedStoryFlags, contains('codex_history_north_ruin'));

      // 잘못된 JSON은 기존 데이터를 망가뜨리지 않고 false 반환
      expect(await repo.importSaveJson('{broken'), isFalse);
      expect((await repo.loadCurrentCharacter())?.name, '백업테스트');
    });
  });
}
