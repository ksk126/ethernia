import 'package:ethernia/data/repositories/local/content_repository.dart';
import 'package:ethernia/domain/models/account_progress.dart';
import 'package:ethernia/domain/models/character.dart';
import 'package:ethernia/domain/models/event_definition.dart';
import 'package:ethernia/domain/models/stats.dart';
import 'package:ethernia/domain/services/codex_service.dart';
import 'package:ethernia/domain/services/event_resolver.dart';
import 'package:ethernia/domain/services/event_scheduler.dart';
import 'package:ethernia/domain/services/random_provider.dart';
import 'package:ethernia/domain/services/reincarnation_tips.dart';
import 'package:ethernia/domain/services/run_ending_service.dart';
import 'package:flutter_test/flutter_test.dart';

Character _makeChar({
  String id = 'lore_1',
  String name = '세라핀',
  int age = 22,
  int gold = 100,
  String? activeRoute,
  Set<String> failedRoutes = const {},
}) {
  return Character(
    id: id,
    name: name,
    raceId: 'human',
    classId: 'mage',
    age: age,
    academyPhase: AcademyPhase.graduated,
    stats: const Stats(
      strength: 10,
      vitality: 10,
      dexterity: 10,
      intelligence: 14,
      wisdom: 12,
    ),
    mainStats: const [StatType.intelligence, StatType.wisdom],
    traitIds: const ['curiosity'],
    gold: gold,
    activeSpecialRouteId: activeRoute,
    failedSpecialRoutes: failedRoutes,
    createdAt: DateTime.utc(2026, 12, 30),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Lore JSON referential integrity', () {
    test('all event monster_id, codex_unlock, and ending_trigger references exist', () async {
      final bundle = await ContentRepository().loadInitialContent(
        forceReload: true,
      );
      final monsterIds = bundle.monsters.map((m) => m.id).toSet();
      final codexIds = bundle.codex.map((c) => c.entryId).toSet();
      final endingIds = bundle.endings.map((e) => e.endingId).toSet();

      for (final event in bundle.events) {
        if (event.legacyEndingKey != null) {
          expect(
            endingIds,
            contains(event.legacyEndingKey),
            reason: 'Unknown legacyEndingKey in ${event.eventId}',
          );
        }
        for (final choice in event.choices) {
          if (choice.monsterId != null) {
            expect(
              monsterIds,
              contains(choice.monsterId),
              reason: 'Unknown monster_id in ${event.eventId}/${choice.choiceId}',
            );
          }
          for (final outcome in [
            choice.successOutcome,
            if (choice.failureOutcome != null) choice.failureOutcome!,
          ]) {
            for (final effect in outcome.effects) {
              if (effect.type == EventEffectType.codexUnlock) {
                expect(
                  codexIds,
                  contains(effect.target),
                  reason: 'Unknown codex id "${effect.target}" in ${event.eventId}',
                );
              }
              if (effect.type == EventEffectType.endingTrigger) {
                expect(
                  endingIds,
                  contains(effect.target),
                  reason: 'Unknown ending id "${effect.target}" in ${event.eventId}',
                );
              }
            }
          }
        }
      }
    });
  });

  group('Special route locking & failure fallback', () {
    test('blocks other route starters during active route and unlocks after fail', () async {
      final events = await ContentRepository().loadEvents();
      final demonStart = events.firstWhere(
        (e) => e.eventId == 'EVT_MAIN_CH2_RABBIT_025',
      );
      final merchantStart = events.firstWhere(
        (e) => e.eventId == 'EVT_ROUTE_MERCHANT_038',
      );
      final scheduler = EventScheduler(randomProvider: RandomProvider(1));

      final inDemonRoute = _makeChar(
        age: 50,
        gold: 360,
        activeRoute: 'route_demon_lord',
      ).copyWith(socialStatus: 9);
      expect(scheduler.isEligible(inDemonRoute, merchantStart), isFalse);

      final failedDemon = _makeChar(
        age: 50,
        gold: 360,
        failedRoutes: const {'route_demon_lord'},
      ).copyWith(socialStatus: 9);
      expect(scheduler.isEligible(failedDemon, demonStart), isFalse);
      expect(scheduler.isEligible(failedDemon, merchantStart), isTrue);
    });

    test('route_start and route_fail effects update character cleanly', () async {
      final events = await ContentRepository().loadEvents();
      final ch2 = events.firstWhere(
        (e) => e.eventId == 'EVT_MAIN_CH2_RABBIT_025',
      );
      final resolver = EventResolver(randomProvider: RandomProvider(1));

      final started = resolver.resolveChoice(
        character: _makeChar(),
        event: ch2,
        choice: ch2.choices.first,
        battleWonOverride: true,
      );
      expect(started.character.activeSpecialRouteId, 'route_demon_lord');

      final declined = resolver.resolveChoice(
        character: started.character,
        event: ch2,
        choice: ch2.choices.last,
      );
      expect(declined.character.activeSpecialRouteId, isNull);
      expect(
        declined.character.failedSpecialRoutes,
        contains('route_demon_lord'),
      );
    });
  });

  group('Codex truth expansion & legacy rumors', () {
    test('sets progressive meta truth flags as codex grows', () async {
      final defs = await ContentRepository().loadCodexDefinitions();
      const codexService = CodexService();
      final hero = _makeChar();
      var account = AccountProgress.initial();

      for (var i = 0; i < 16; i++) {
        final def = defs[i];
        account = codexService.unlockOrAdvance(
          account: account,
          entryId: def.entryId,
          category: def.category,
          discoverer: hero,
          historyNote: '테스트 해금 $i',
          definition: def,
        );
      }

      expect(CodexService.currentTruthLevel(account), 3);
      expect(
        account.unlockedStoryFlags,
        containsAll([
          'meta_truth_level_1',
          'meta_truth_level_2',
          'meta_truth_level_3',
        ]),
      );
    });

    test('eternal chronicler ending leaves legacy rumor with character name', () async {
      final bundle = await ContentRepository().loadInitialContent(
        forceReload: true,
      );
      final chroniclerEnding = bundle.endings.firstWhere(
        (e) => e.endingId == 'ending_eternal_chronicler',
      );
      const endingService = RunEndingService();
      final ended = endingService.finalizeRun(
        character: _makeChar(name: '아벨', age: 42),
        account: AccountProgress.initial(),
        finalStatus: RunStatus.ended,
        ending: chroniclerEnding,
      );

      expect(
        ended.account.unlockedStoryFlags,
        contains('legacy_ending_ending_eternal_chronicler'),
      );

      final rumorEvent = bundle.events.firstWhere(
        (e) => e.eventId == 'EVT_LEGACY_CHRONICLER_046',
      );
      final scheduler = EventScheduler(randomProvider: RandomProvider(1));
      final nextLife = _makeChar(id: 'next_1', name: '루나', age: 17);

      expect(
        scheduler.isEligible(
          nextLife,
          rumorEvent,
          accountFlags: ended.account.unlockedStoryFlags,
        ),
        isTrue,
      );

      final legacyName = ReincarnationTips.findLegacyCharacterName(
        ended.account,
        rumorEvent.legacyEndingKey!,
      );
      expect(legacyName, '아벨');

      final resolved = EventResolver(randomProvider: RandomProvider(1))
          .resolveChoice(
            character: nextLife,
            event: rumorEvent,
            choice: rumorEvent.choices.single,
            legacyName: legacyName,
          );
      expect(resolved.outcome.resultText, contains('아벨'));

      final tips = ReincarnationTips.getTipsForAccount(ended.account);
      expect(tips.any((t) => t.contains('영원한 기록자')), isTrue);
    });
  });

  group('Story pacing, no chapter labels, and hard gates', () {
    test('no event title contains chapter labels or special ending prefix', () async {
      final events = await ContentRepository().loadEvents();
      final badPattern = RegExp(r'제\d+장|특수엔딩\.');
      for (final event in events) {
        expect(
          badPattern.hasMatch(event.title),
          isFalse,
          reason: 'Unexpected prefix in "${event.title}" (${event.eventId})',
        );
      }
    });

    test('all ending events require age >= 48 and meta endings block first run', () async {
      final events = await ContentRepository().loadEvents();
      for (final event in events) {
        final triggersEnding = event.choices.any(
          (c) => c.successOutcome.effects.any(
            (e) => e.type == EventEffectType.endingTrigger,
          ),
        );
        if (triggersEnding) {
          expect(
            event.yearMin,
            greaterThanOrEqualTo(48),
            reason: '${event.eventId} allows ending too early at ${event.yearMin}',
          );
        }
      }

      final creatorEvent = events.firstWhere(
        (e) => e.eventId == 'EVT_META_CREATOR_043',
      );
      final scheduler = EventScheduler(randomProvider: RandomProvider(1));
      final richFlags = {
        'meta_truth_secret_4',
        'meta_truth_history_4',
        'meta_truth_region_3',
        'meta_truth_level_4',
      };
      final items = [
        'ancient_tablet',
        'world_tree_leaf',
        'ancient_seal_fragment',
        'black_crystal',
      ];
      final elderHero = _makeChar(age: 60).copyWith(
        stats: const Stats(
          strength: 16,
          vitality: 16,
          dexterity: 15,
          intelligence: 18,
          wisdom: 16,
        ),
        inventory: items,
      );

      // 첫 플레이(totalRuns: 1)에서는 도감·아이템·나이가 다 충족돼도 불가
      expect(
        scheduler.isEligible(
          elderHero,
          creatorEvent,
          accountFlags: richFlags,
          codexCount: 40,
          totalRuns: 1,
        ),
        isFalse,
      );
      // 22세에서도 불가
      expect(
        scheduler.isEligible(
          elderHero.copyWith(age: 22),
          creatorEvent,
          accountFlags: richFlags,
          codexCount: 40,
          totalRuns: 5,
        ),
        isFalse,
      );
      // 다회차 + 52세 이상 + 모든 조건 달성 시 가능
      expect(
        scheduler.isEligible(
          elderHero,
          creatorEvent,
          accountFlags: richFlags,
          codexCount: 40,
          totalRuns: 2,
        ),
        isTrue,
      );
    });

    test('enforces route cooldown and relative stat gain gates', () async {
      final events = await ContentRepository().loadEvents();
      final ch3 = events.firstWhere(
        (e) => e.eventId == 'EVT_MAIN_CH3_DARKNESS_026',
      );
      final scheduler = EventScheduler(randomProvider: RandomProvider(1));

      final justStarted = _makeChar(
        age: 24,
        activeRoute: 'route_demon_lord',
      ).copyWith(
        flags: const {'black_mana_trace'},
        inventory: const ['black_crystal'],
        stats: const Stats(
          strength: 14,
          vitality: 14,
          dexterity: 14,
          intelligence: 14,
          wisdom: 14,
        ),
        routeLastStepAge: const {'route_demon_lord': 22},
      );
      // 쿨다운(4년) 미충족 시 바로 다음/2년 뒤에는 불가
      expect(scheduler.isEligible(justStarted, ch3), isFalse);
      // 쿨다운 충족 시 가능
      expect(scheduler.isEligible(justStarted.copyWith(age: 26), ch3), isTrue);

      // 상대 +N 능력치 조건 직접 검증
      final gainEvent = EventDefinition(
        eventId: 'EVT_GAIN_TEST',
        title: '성장 관문 테스트',
        description: '테스트',
        category: EventCategory.special,
        yearMin: 20,
        yearMax: 60,
        conditions: EventConditions(
          minRouteStatGains: const {StatType.strength: 2.0},
        ),
        weight: 10,
        deferrable: false,
        specialRouteId: 'route_test',
        choices: const [],
        chronicleText: '',
      );
      final baseChar = _makeChar(age: 25, activeRoute: 'route_test').copyWith(
        routeBaselineStats: const {
          'route_test': Stats(
            strength: 10,
            vitality: 10,
            dexterity: 10,
            intelligence: 10,
            wisdom: 10,
          ),
        },
        stats: const Stats(
          strength: 11.5,
          vitality: 10,
          dexterity: 10,
          intelligence: 10,
          wisdom: 10,
        ),
      );
      expect(scheduler.isEligible(baseChar, gainEvent), isFalse);
      expect(
        scheduler.isEligible(
          baseChar.copyWith(
            stats: const Stats(
              strength: 12.0,
              vitality: 10,
              dexterity: 10,
              intelligence: 10,
              wisdom: 10,
            ),
          ),
          gainEvent,
        ),
        isTrue,
      );
    });
  });

  group('Difficulty, deferrable daily events, and conditional twists', () {
    test('all daily events are deferrable and shop choices enforce minGold', () async {
      final events = await ContentRepository().loadEvents();
      final requiredDaily = events.where(
        (e) => e.category == EventCategory.daily && !e.deferrable,
      );
      expect(
        requiredDaily,
        isEmpty,
        reason:
            'Daily events should not be mandatory: ${requiredDaily.map((e) => e.eventId).join(', ')}',
      );

      final shop = events.firstWhere((e) => e.eventId == 'EVT_DAILY_SHOP_083');
      final buyPotion = shop.choices.firstWhere(
        (c) => c.choiceId == 'shop_buy_potion',
      );
      final buyHerb = shop.choices.firstWhere(
        (c) => c.choiceId == 'shop_buy_herb',
      );
      expect(buyPotion.minGold, 40);
      expect(buyHerb.minGold, 90);
    });

    test('boss and story monsters are buffed while starter rabbits stay modest', () async {
      final monsters = await ContentRepository().loadMonsters();
      final byId = {for (final m in monsters) m.id: m};

      expect(byId['demon_lord']!.hp, greaterThanOrEqualTo(500));
      expect(byId['demon_commander']!.hp, greaterThanOrEqualTo(400));
      expect(byId['ruin_golem']!.hp, greaterThanOrEqualTo(250));
      expect(byId['mountain_rabbit']!.hp, lessThanOrEqualTo(25));
      expect(byId['corrupted_rabbit']!.hp, lessThanOrEqualTo(35));
    });

    test('conditional outcome variants branch on stats, relationships, and scams', () async {
      final events = await ContentRepository().loadEvents();
      final reunion = events.firstWhere(
        (e) => e.eventId == 'EVT_OLD_FRIEND_REUNION_011',
      );
      final lostChild = events.firstWhere(
        (e) => e.eventId == 'EVT_DAILY_LOST_CHILD_070',
      );

      final shareDrinks = reunion.choices.firstWhere(
        (c) => c.choiceId == 'share_drinks',
      );
      final investTogether = reunion.choices.firstWhere(
        (c) => c.choiceId == 'invest_together',
      );
      final guideChild = lostChild.choices.firstWhere(
        (c) => c.choiceId == 'guide_child',
      );

      final lowRelLowDex = _makeChar(age: 24).copyWith(
        relationships: const {'npc_rival': 0},
        stats: const Stats(
          strength: 10,
          vitality: 10,
          dexterity: 9,
          intelligence: 10,
          wisdom: 10,
        ),
      );
      final drinkOutcomes = <String>{};
      final investOutcomes = <String>{};
      final childOutcomes = <String>{};
      for (var seed = 1; seed <= 80; seed++) {
        final resolver = EventResolver(randomProvider: RandomProvider(seed));
        drinkOutcomes.add(
          resolver
              .resolveChoice(
                character: lowRelLowDex,
                event: reunion,
                choice: shareDrinks,
              )
              .outcome
              .outcomeId,
        );
        investOutcomes.add(
          resolver
              .resolveChoice(
                character: lowRelLowDex,
                event: reunion,
                choice: investTogether,
              )
              .outcome
              .outcomeId,
        );
        childOutcomes.add(
          resolver
              .resolveChoice(
                character: lowRelLowDex,
                event: lostChild,
                choice: guideChild,
              )
              .outcome
              .outcomeId,
        );
      }

      expect(drinkOutcomes, contains('reunion_awkward'));
      expect(drinkOutcomes, contains('reunion_robbed'));
      expect(drinkOutcomes, isNot(contains('reunion_warm')));
      expect(investOutcomes, contains('reunion_scam'));
      expect(childOutcomes, contains('child_scam_ambush'));
      expect(childOutcomes, contains('child_pickpocket'));
    });
  });
}
