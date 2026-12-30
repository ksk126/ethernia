import 'package:ethernia/data/repositories/local/content_repository.dart';
import 'package:ethernia/domain/config/game_config.dart';
import 'package:ethernia/domain/models/account_progress.dart';
import 'package:ethernia/domain/models/character.dart';
import 'package:ethernia/domain/models/character_class.dart';
import 'package:ethernia/domain/models/race.dart';
import 'package:ethernia/domain/models/stats.dart';
import 'package:ethernia/domain/services/aging_service.dart';
import 'package:ethernia/domain/services/battle_resolver.dart';
import 'package:ethernia/domain/services/codex_service.dart';
import 'package:ethernia/domain/services/random_provider.dart';
import 'package:ethernia/domain/services/run_ending_service.dart';
import 'package:flutter_test/flutter_test.dart';

Character _makeHero({
  int age = 18,
  String classId = 'warrior',
  Stats stats = const Stats(
    strength: 12,
    vitality: 12,
    dexterity: 10,
    intelligence: 8,
    wisdom: 8,
  ),
  List<String> traitIds = const ['sword_talent'],
}) {
  return Character(
    id: 'hero_1',
    name: '아르민',
    raceId: 'human',
    classId: classId,
    age: age,
    academyPhase: AcademyPhase.graduated,
    stats: stats,
    mainStats: const [StatType.strength, StatType.vitality],
    traitIds: traitIds,
    createdAt: DateTime.utc(2026, 12, 29),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Week 3 content bundles', () {
    test('loads monsters (21), codex entries (79), and endings (22)', () async {
      final bundle = await ContentRepository().loadInitialContent(
        forceReload: true,
      );

      expect(bundle.monsters.length, 21);
      expect(bundle.codex.length, 79);
      expect(
        bundle.codex.map((c) => c.category).toSet(),
        equals(CodexCategory.values.toSet()),
      );
      expect(bundle.endings.length, 22);
    });
  });

  group('AgingService', () {
    test('grows all stats in 15~29 with main stats faster than secondary', () {
      final service = AgingService(randomProvider: RandomProvider(10));
      final start = _makeHero(age: 20, traitIds: const []);
      final result = service.applyAnnualAging(start);

      expect(result.ageBand, AgeBand.growth);
      for (final stat in StatType.values) {
        expect(result.deltas[stat]!, greaterThan(0));
      }
      expect(
        result.deltas[StatType.strength]!,
        greaterThan(result.deltas[StatType.dexterity]!),
      );
      expect(
        result.deltas[StatType.vitality]!,
        greaterThan(result.deltas[StatType.intelligence]!),
      );
    });

    test('declines mildly at 30~49 and more steeply at 50~69', () {
      final serviceMild = AgingService(randomProvider: RandomProvider(22));
      final serviceHeavy = AgingService(randomProvider: RandomProvider(22));

      final mild = serviceMild.applyAnnualAging(
        _makeHero(age: 35, traitIds: const []),
      );
      final heavy = serviceHeavy.applyAnnualAging(
        _makeHero(age: 55, traitIds: const []),
      );

      expect(mild.ageBand, AgeBand.mildDecline);
      expect(heavy.ageBand, AgeBand.heavyDecline);
      expect(mild.deltas[StatType.strength]!, lessThan(0));
      expect(
        heavy.deltas[StatType.strength]!.abs(),
        greaterThan(mild.deltas[StatType.strength]!.abs()),
      );
    });

    test('respects minimum stat floor during extreme aging', () {
      final service = AgingService(randomProvider: RandomProvider(3));
      final frail = _makeHero(
        age: 80,
        traitIds: const [],
        stats: const Stats(
          strength: 1.1,
          vitality: 1.1,
          dexterity: 1.1,
          intelligence: 1.1,
          wisdom: 1.1,
        ),
      );
      final result = service.applyAnnualAging(frail);
      for (final stat in StatType.values) {
        expect(
          result.character.stats.getValue(stat),
          greaterThanOrEqualTo(GameConfig.minStatFloor),
        );
      }
    });
  });

  group('BattleResolver', () {
    test('strong hero defeats forest slime and receives logs and gold', () async {
      final monsters = await ContentRepository().loadMonsters();
      final slime = monsters.firstWhere((m) => m.id == 'forest_slime');
      final resolver = BattleResolver(randomProvider: RandomProvider(5));

      final result = resolver.resolveBattle(
        character: _makeHero(),
        monster: slime,
        stance: BattleStance.aggressive,
      );

      expect(result.outcome, BattleOutcomeType.victory);
      expect(result.goldReward, slime.goldReward);
      expect(result.logs.length, greaterThanOrEqualTo(2));
    });

    test('frail hero loses to ancient sentinel', () async {
      final monsters = await ContentRepository().loadMonsters();
      final boss = monsters.firstWhere((m) => m.id == 'ancient_sentinel');
      final resolver = BattleResolver(randomProvider: RandomProvider(8));
      final weak = _makeHero(
        stats: const Stats(
          strength: 6,
          vitality: 6,
          dexterity: 6,
          intelligence: 6,
          wisdom: 6,
        ),
        traitIds: const [],
      );

      final result = resolver.resolveBattle(
        character: weak,
        monster: boss,
        stance: BattleStance.defensive,
      );

      expect(result.outcome, BattleOutcomeType.defeat);
      expect(result.goldReward, 0);
    });
  });

  group('CodexService', () {
    test('unlocks level 1 and advances without exceeding maxLevel', () async {
      final defs = await ContentRepository().loadCodexDefinitions();
      final slimeDef = defs.firstWhere(
        (d) => d.entryId == 'monster_forest_slime',
      );
      const service = CodexService();
      final hero = _makeHero();

      var account = AccountProgress.initial();
      account = service.unlockOrAdvance(
        account: account,
        entryId: slimeDef.entryId,
        category: CodexCategory.monster,
        discoverer: hero,
        historyNote: '첫 조우',
        definition: slimeDef,
      );
      expect(account.codex[slimeDef.entryId]?.discoveredLevel, 1);
      expect(account.codex[slimeDef.entryId]?.firstDiscoveredBy, '아르민');
      expect(account.unlockedStoryFlags, contains('codex_monster_forest_slime'));

      for (var i = 0; i < 5; i++) {
        account = service.unlockOrAdvance(
          account: account,
          entryId: slimeDef.entryId,
          category: CodexCategory.monster,
          discoverer: hero,
          historyNote: '반복 전투 $i',
          advanceIfUnlocked: true,
          definition: slimeDef,
        );
      }
      expect(
        account.codex[slimeDef.entryId]?.discoveredLevel,
        slimeDef.maxLevel,
      );
    });
  });

  group('RunEndingService', () {
    test('archives only ending runs, not deaths or retirements', () async {
      final endings = await ContentRepository().loadEndings();
      final guardianEnding = endings.firstWhere(
        (e) => e.endingId == 'ending_kingdom_guardian',
      );
      const race = Race(
        id: 'human',
        name: '인간',
        description: '',
        dialogueTag: 'race_human',
      );
      const cls = CharacterClass(
        id: 'warrior',
        name: '전사',
        description: '',
        roleSummary: '',
      );
      const service = RunEndingService();

      final ended = service.finalizeRun(
        character: _makeHero(age: 40),
        account: AccountProgress.initial(),
        finalStatus: RunStatus.ended,
        ending: guardianEnding,
        race: race,
        characterClass: cls,
      );
      expect(ended.archived, isTrue);
      expect(ended.account.archive.length, 1);
      expect(
        ended.account.unlockedEndings,
        contains('ending_kingdom_guardian'),
      );
      expect(ended.summaryNarrative, contains('아르민'));

      final died = service.finalizeRun(
        character: _makeHero(age: 28),
        account: AccountProgress.initial(),
        finalStatus: RunStatus.died,
        race: race,
        characterClass: cls,
      );
      expect(died.archived, isFalse);
      expect(died.account.archive, isEmpty);

      final retired = service.finalizeRun(
        character: _makeHero(age: 62),
        account: AccountProgress.initial(),
        finalStatus: RunStatus.retired,
        race: race,
        characterClass: cls,
      );
      expect(retired.archived, isFalse);
      expect(retired.account.archive, isEmpty);
    });
  });
}
