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

      final inDemonRoute = _makeChar(activeRoute: 'route_demon_lord');
      expect(scheduler.isEligible(inDemonRoute, merchantStart), isFalse);

      final failedDemon = _makeChar(failedRoutes: const {'route_demon_lord'});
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
}
