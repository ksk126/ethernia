import 'package:ethernia/data/repositories/local/content_repository.dart';
import 'package:ethernia/domain/models/account_progress.dart';
import 'package:ethernia/domain/models/character.dart';
import 'package:ethernia/domain/models/character_class.dart';
import 'package:ethernia/domain/models/chronicle_entry.dart';
import 'package:ethernia/domain/models/monster.dart';
import 'package:ethernia/domain/models/race.dart';
import 'package:ethernia/domain/models/stats.dart';
import 'package:ethernia/domain/services/battle_resolver.dart';
import 'package:ethernia/domain/services/random_provider.dart';
import 'package:ethernia/domain/services/run_ending_service.dart';
import 'package:ethernia/features/battle/battle_sprite_registry.dart';
import 'package:ethernia/features/battle/battle_stage_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Character _makeCharacter({
  String id = 'obit_1',
  String name = '에드릭',
  int age = 26,
  Map<String, int> relationships = const {},
  List<ChronicleEntry> chronicle = const [],
}) {
  return Character(
    id: id,
    name: name,
    raceId: 'human',
    classId: 'warrior',
    age: age,
    academyPhase: AcademyPhase.graduated,
    stats: const Stats(
      strength: 12,
      vitality: 12,
      dexterity: 10,
      intelligence: 9,
      wisdom: 9,
    ),
    mainStats: const [StatType.strength, StatType.vitality],
    traitIds: const ['sword_talent'],
    relationships: relationships,
    chronicle: chronicle,
    createdAt: DateTime.utc(2026, 12, 30),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Battle metadata and sprite registry', () {
    test('records structured action types and HP snapshots per turn', () async {
      final monsters = await ContentRepository().loadMonsters();
      final golem = monsters.firstWhere((m) => m.id == 'ruin_golem');
      final resolver = BattleResolver(randomProvider: RandomProvider(14));

      final result = resolver.resolveBattle(
        character: _makeCharacter(),
        monster: golem,
        stance: BattleStance.defensive,
      );

      expect(result.logs.first.actionType, BattleActionType.intro);
      expect(
        result.logs.any((e) => e.actionType == BattleActionType.playerAttack),
        isTrue,
      );
      expect(
        result.logs.any(
          (e) =>
              e.actionType == BattleActionType.playerDefend ||
              e.actionType == BattleActionType.playerDodge,
        ),
        isTrue,
      );
      for (final entry in result.logs) {
        expect(entry.playerHpAfter, isNotNull);
        expect(entry.monsterHpAfter, isNotNull);
        expect(entry.playerHpAfter!, greaterThanOrEqualTo(0));
        expect(entry.monsterHpAfter!, greaterThanOrEqualTo(0));
      }
    });

    test('defines pixel sprites for all classes and monsters', () async {
      final bundle = await ContentRepository().loadInitialContent(
        forceReload: true,
      );
      for (final cls in bundle.classes) {
        expect(BattleSpriteRegistry.classSprites.containsKey(cls.id), isTrue);
      }
      for (final monster in bundle.monsters) {
        expect(
          BattleSpriteRegistry.monsterSprites.containsKey(monster.id),
          isTrue,
        );
      }
    });

    test('consumes healing_potion automatically before dying and applies bonusMaxHp', () {
      const boss = MonsterDefinition(
        id: 'demon_lord',
        name: '마왕',
        description: '테스트 보스',
        tier: 5,
        hp: 230,
        attack: 35,
        defense: 20,
        speed: 14,
        goldReward: 250,
        codexEntryId: 'monster_demon_lord',
      );
      final heroWithoutPotion = _makeCharacter();
      final heroWithPotion = heroWithoutPotion.copyWith(
        inventory: const ['healing_potion'],
      );
      final resolver1 = BattleResolver(randomProvider: RandomProvider(7));
      final resolver2 = BattleResolver(randomProvider: RandomProvider(7));

      final withoutResult = resolver1.resolveBattle(
        character: heroWithoutPotion,
        monster: boss,
        stance: BattleStance.aggressive,
      );
      final withResult = resolver2.resolveBattle(
        character: heroWithPotion,
        monster: boss,
        stance: BattleStance.aggressive,
        bonusMaxHp: 12,
      );

      expect(withResult.playerMaxHp, withoutResult.playerMaxHp + 12);
      expect(withResult.consumedReviveItems, contains('healing_potion'));
      expect(
        withResult.logs.any((e) => e.actionType == BattleActionType.playerRevive),
        isTrue,
      );
    });
  });

  group('Enhanced death narrative', () {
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
    const endingService = RunEndingService();

    test('includes resolved events and relationship names when present', () {
      final character = _makeCharacter(
        relationships: const {'npc_rival': 4},
        chronicle: [
          ChronicleEntry(
            age: 15,
            eventId: 'academy_admission',
            narrativeText: '입학했다.',
            timestamp: DateTime.utc(2026, 12, 30),
          ),
          ChronicleEntry(
            age: 16,
            eventId: 'EVT_ACADEMY_SWORD_001',
            choiceId: 'steady_drill',
            narrativeText: '연무장에서 검술 기본기를 성실히 익혔다.',
            timestamp: DateTime.utc(2026, 12, 30),
          ),
          ChronicleEntry(
            age: 20,
            eventId: 'EVT_GUILD_REQUEST_009',
            outcomeId: 'expired',
            narrativeText: '미뤄 두었던 사건이 만료되었다.',
            timestamp: DateTime.utc(2026, 12, 30),
          ),
          ChronicleEntry(
            age: 22,
            eventId: 'EVT_NORTH_RUIN_010',
            choiceId: 'decipher_seal',
            narrativeText: '북부 유적의 봉인문을 열었다.',
            timestamp: DateTime.utc(2026, 12, 30),
          ),
        ],
      );

      final result = endingService.finalizeRun(
        character: character,
        account: AccountProgress.initial(),
        finalStatus: RunStatus.died,
        race: race,
        characterClass: cls,
        relationshipNameMap: const {'npc_rival': '아카데미의 동기'},
      );

      expect(result.archived, isFalse);
      expect(
        result.summaryNarrative,
        contains('에드릭은 인간 전사로서 15세에 시작한 여정을 26세에 마쳤다.'),
      );
      expect(
        result.summaryNarrative,
        contains('그는 16세에 연무장에서 검술 기본기를 성실히 익혔다.'),
      );
      expect(
        result.summaryNarrative,
        contains('22세에 북부 유적의 봉인문을 열었다.'),
      );
      expect(result.summaryNarrative, isNot(contains('만료되었다')));
      expect(result.summaryNarrative, contains('아카데미의 동기'));
      expect(result.summaryNarrative, contains('기억과 도감 단서는 인연으로 이어진다.'));
    });

    test('mentions lack of close relationships when none exist', () {
      final character = _makeCharacter(relationships: const {});
      final result = endingService.finalizeRun(
        character: character,
        account: AccountProgress.initial(),
        finalStatus: RunStatus.died,
        race: race,
        characterClass: cls,
      );

      expect(
        result.summaryNarrative.contains('친한 사람은 없었다') ||
            result.summaryNarrative.contains('홀로 자신의 길'),
        isTrue,
      );
    });
  });

  group('BattleStageView widget', () {
    testWidgets('renders VS dot arena and supports skipping to result', (
      WidgetTester tester,
    ) async {
      const slime = MonsterDefinition(
        id: 'forest_slime',
        name: '숲 슬라임',
        description: '테스트 슬라임',
        tier: 1,
        hp: 26,
        attack: 6,
        defense: 3,
        speed: 6,
        goldReward: 18,
        codexEntryId: 'monster_forest_slime',
      );
      final battle = BattleResolver(randomProvider: RandomProvider(5))
          .resolveBattle(
            character: _makeCharacter(),
            monster: slime,
            stance: BattleStance.aggressive,
          );

      var finished = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: BattleStageView(
                playerName: '에드릭',
                classId: 'warrior',
                battleResult: battle,
                turnDuration: const Duration(milliseconds: 500),
                onFinish: () => finished = true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('VS'), findsOneWidget);
      expect(find.text('에드릭'), findsOneWidget);
      expect(find.text('숲 슬라임'), findsOneWidget);
      expect(find.text('전투 스킵'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 550));
      expect(find.text('1턴'), findsOneWidget);

      await tester.tap(find.text('전투 스킵'));
      await tester.pump();
      expect(finished, isTrue);
    });
  });
}
