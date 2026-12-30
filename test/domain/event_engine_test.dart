import 'package:ethernia/data/repositories/local/content_repository.dart';
import 'package:ethernia/domain/config/game_config.dart';
import 'package:ethernia/domain/models/character.dart';
import 'package:ethernia/domain/models/event_definition.dart';
import 'package:ethernia/domain/models/stats.dart';
import 'package:ethernia/domain/services/event_resolver.dart';
import 'package:ethernia/domain/services/event_scheduler.dart';
import 'package:ethernia/domain/services/random_provider.dart';
import 'package:ethernia/domain/services/yearly_progression_service.dart';
import 'package:flutter_test/flutter_test.dart';

Character _makeCharacter({
  int age = GameConfig.startingAge,
  String raceId = 'human',
  String classId = 'warrior',
  AcademyPhase academyPhase = AcademyPhase.enrolled,
  Set<String> flags = const {},
  List<CharacterEventState> eventStates = const [],
  List<String> pendingFollowUpIds = const [],
}) {
  return Character(
    id: 'char_test',
    name: '테스터',
    raceId: raceId,
    classId: classId,
    age: age,
    academyPhase: academyPhase,
    stats: const Stats(
      strength: 12,
      vitality: 10,
      dexterity: 10,
      intelligence: 10,
      wisdom: 8,
    ),
    mainStats: const [StatType.strength, StatType.vitality],
    traitIds: const ['sword_talent'],
    flags: flags,
    eventStates: eventStates,
    pendingFollowUpIds: pendingFollowUpIds,
    createdAt: DateTime.utc(2026, 12, 29),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Events content', () {
    test('loads 90 valid MVP events with unique IDs', () async {
      final repo = ContentRepository();
      final events = await repo.loadEvents();

      expect(events.length, 90);
      final ids = events.map((e) => e.eventId).toSet();
      expect(ids.length, 90);
      for (final event in events) {
        expect(event.choices, isNotEmpty);
      }
    });
  });

  group('EventScheduler', () {
    test('rolls annual event count in [1, 3] near 65/25/10 ratio', () {
      final scheduler = EventScheduler(randomProvider: RandomProvider(123));
      final counts = {1: 0, 2: 0, 3: 0};
      const samples = 2000;

      for (var i = 0; i < samples; i++) {
        final count = scheduler.rollAnnualEventCount();
        expect(count, inInclusiveRange(1, 3));
        counts[count] = counts[count]! + 1;
      }

      expect(counts[1]! / samples, closeTo(0.65, 0.05));
      expect(counts[2]! / samples, closeTo(0.25, 0.05));
      expect(counts[3]! / samples, closeTo(0.10, 0.04));
    });

    test('filters events by race, class, academy phase, and flags', () async {
      final events = await ContentRepository().loadEvents();
      final scheduler = EventScheduler(randomProvider: RandomProvider(1));

      final elfEvent = events.firstWhere(
        (e) => e.eventId == 'EVT_ACADEMY_ELF_HERITAGE_006',
      );
      final ruinEvent = events.firstWhere(
        (e) => e.eventId == 'EVT_NORTH_RUIN_010',
      );
      final reunionEvent = events.firstWhere(
        (e) => e.eventId == 'EVT_OLD_FRIEND_REUNION_011',
      );

      expect(
        scheduler.isEligible(_makeCharacter(raceId: 'human'), elfEvent),
        isFalse,
      );
      expect(
        scheduler.isEligible(_makeCharacter(raceId: 'elf'), elfEvent),
        isTrue,
      );

      expect(
        scheduler.isEligible(_makeCharacter(age: 18), ruinEvent),
        isFalse,
      );
      expect(
        scheduler.isEligible(
          _makeCharacter(age: 18, flags: const {'found_north_ruin_clue'}),
          ruinEvent,
        ),
        isTrue,
      );

      expect(
        scheduler.isEligible(
          _makeCharacter(age: 20, academyPhase: AcademyPhase.enrolled),
          reunionEvent,
        ),
        isFalse,
      );
      expect(
        scheduler.isEligible(
          _makeCharacter(age: 20, academyPhase: AcademyPhase.graduated),
          reunionEvent,
        ),
        isTrue,
      );
    });

    test('prioritizes eligible follow-up events when scheduling', () async {
      final events = await ContentRepository().loadEvents();
      final scheduler = EventScheduler(randomProvider: RandomProvider(9));
      final character = _makeCharacter(
        age: 19,
        academyPhase: AcademyPhase.graduated,
        flags: const {'found_north_ruin_clue'},
        pendingFollowUpIds: const ['EVT_NORTH_RUIN_010'],
      );

      final result = scheduler.selectEventsForYear(
        character: character,
        eventPool: events,
        overrideCount: 1,
      );

      expect(result.selectedEvents.single.eventId, 'EVT_NORTH_RUIN_010');
      expect(result.consumedFollowUpIds, contains('EVT_NORTH_RUIN_010'));
    });
  });

  group('YearlyProgressionService & EventResolver', () {
    test('academy skip records flag, chronicle, and schedules age 15 events', () async {
      final events = await ContentRepository().loadEvents();
      final service = YearlyProgressionService(
        scheduler: EventScheduler(randomProvider: RandomProvider(4)),
      );

      final updated = service.completeAcademyPrologue(
        character: _makeCharacter(),
        eventPool: events,
        skipped: true,
        overrideFirstYearCount: 1,
      );

      expect(updated.isAcademyPrologueFinished, isTrue);
      expect(updated.flags, contains(GameConfig.academyPrologueSkippedFlag));
      // 15세 필수 입학 시험 1건 + 배정 이벤트 1건
      expect(
        updated.currentYearEvents.any(
          (e) => e.eventId == 'EVT_ACADEMY_ENTRANCE_EXAM_059',
        ),
        isTrue,
      );
      expect(updated.currentYearEvents.length, 2);
      expect(updated.chronicle, isNotEmpty);
    });

    test('blocks advancing year when required event is unresolved', () {
      final requiredEvent = EventDefinition(
        eventId: 'EVT_REQ',
        title: '필수 시험',
        description: '반드시 처리해야 하는 사건',
        category: EventCategory.growth,
        yearMin: 15,
        yearMax: 20,
        conditions: EventConditions(),
        weight: 10,
        deferrable: false,
        choices: [
          EventChoice(
            choiceId: 'ok',
            label: '응시',
            successOutcome: EventOutcome(
              outcomeId: 'done',
              resultText: '완료',
              effects: const [
                EventEffect(
                  type: EventEffectType.statDelta,
                  target: 'str',
                  value: 0.5,
                ),
                EventEffect(
                  type: EventEffectType.goldDelta,
                  target: 'gold',
                  value: 15,
                ),
              ],
            ),
          ),
        ],
        chronicleText: '필수 시험을 마쳤다.',
      );

      final character = _makeCharacter(
        eventStates: const [
          CharacterEventState(
            eventId: 'EVT_REQ',
            status: EventStatus.requiredPending,
            appearedAtAge: 15,
          ),
        ],
      );

      final service = YearlyProgressionService(
        scheduler: EventScheduler(randomProvider: RandomProvider(2)),
      );

      expect(
        () => service.advanceYear(character: character, eventPool: [requiredEvent]),
        throwsStateError,
      );

      final resolver = EventResolver(randomProvider: RandomProvider(2));
      final resolved = resolver.resolveChoice(
        character: character,
        event: requiredEvent,
        choice: requiredEvent.choices.single,
      );

      expect(resolved.character.hasUnresolvedRequiredEvents, isFalse);
      expect(resolved.character.stats.getValue(StatType.strength), closeTo(12.5, 1e-9));
      expect(resolved.character.gold, 15);
      expect(resolved.character.chronicle.length, 1);

      final nextYear = service.advanceYear(
        character: resolved.character,
        eventPool: const [],
      );
      expect(nextYear.character.age, 16);
    });

    test('defers once per year, carries over, and expires past deadline', () {
      final deferEvent = EventDefinition(
        eventId: 'EVT_DEF',
        title: '보류 가능 사건',
        description: '미룰 수 있는 사건',
        category: EventCategory.special,
        yearMin: 15,
        yearMax: 25,
        conditions: EventConditions(),
        weight: 10,
        deferrable: true,
        maxDefer: 1,
        choices: [
          EventChoice(
            choiceId: 'go',
            label: '진행',
            successOutcome: EventOutcome(
              outcomeId: 'ok',
              resultText: '진행 완료',
            ),
          ),
        ],
        chronicleText: '보류 가능 사건.',
      );

      final resolver = EventResolver(randomProvider: RandomProvider(3));
      final service = YearlyProgressionService(
        scheduler: EventScheduler(randomProvider: RandomProvider(3)),
      );

      var character = _makeCharacter(
        age: 15,
        eventStates: const [
          CharacterEventState(
            eventId: 'EVT_DEF',
            status: EventStatus.deferrable,
            appearedAtAge: 15,
            deadline: 16,
          ),
        ],
      );

      expect(resolver.canDefer(character, deferEvent), isTrue);
      character = resolver.deferEvent(character: character, event: deferEvent);
      // 같은 나이에 두 번 연속 보류할 수 없어야 한다.
      expect(resolver.canDefer(character, deferEvent), isFalse);

      // 16세: 이월 이벤트로 유지됨
      character = service
          .advanceYear(character: character, eventPool: [deferEvent])
          .character;
      expect(character.age, 16);
      expect(character.deferredEvents.map((e) => e.eventId), contains('EVT_DEF'));
      expect(resolver.canDefer(character, deferEvent), isFalse);

      // 17세: deadline(16) 초과로 만료 처리 및 연대기 기록
      final expiredResult = service.advanceYear(
        character: character,
        eventPool: [deferEvent],
      );
      expect(expiredResult.character.age, 17);
      expect(expiredResult.expiredEventIds, contains('EVT_DEF'));
      expect(expiredResult.character.deferredEvents, isEmpty);
      expect(
        expiredResult.character.chronicle.last.narrativeText,
        contains('기한이 지나'),
      );
    });

    test('graduates from academy after academyEndAge', () {
      final service = YearlyProgressionService(
        scheduler: EventScheduler(randomProvider: RandomProvider(5)),
      );
      final character = _makeCharacter(
        age: GameConfig.academyEndAge,
        academyPhase: AcademyPhase.enrolled,
      );

      final result = service.advanceYear(character: character, eventPool: const []);
      expect(result.graduatedThisYear, isTrue);
      expect(result.character.academyPhase, AcademyPhase.graduated);
      expect(result.character.age, GameConfig.academyEndAge + 1);
    });

    test('loads legacy v1 character JSON without pendingFollowUpIds', () {
      final original = _makeCharacter();
      final json = original.toJson()..remove('pendingFollowUpIds');
      final restored = Character.fromJson(json);

      expect(restored.pendingFollowUpIds, isEmpty);
      expect(restored.name, original.name);
    });
  });
}
