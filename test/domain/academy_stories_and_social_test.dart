import 'package:ethernia/data/repositories/local/content_repository.dart';
import 'package:ethernia/domain/models/character.dart';
import 'package:ethernia/domain/models/event_definition.dart';
import 'package:ethernia/domain/models/stats.dart';
import 'package:ethernia/domain/services/academy_story_service.dart';
import 'package:ethernia/domain/services/event_resolver.dart';
import 'package:ethernia/domain/services/event_scheduler.dart';
import 'package:ethernia/domain/services/random_provider.dart';
import 'package:ethernia/domain/services/yearly_progression_service.dart';
import 'package:flutter_test/flutter_test.dart';

Character _makeStudent({
  int age = 15,
  int month = 3,
  int socialStatus = 0,
  Map<String, int> relationships = const {},
  Set<String> academyTitles = const {},
  AcademyPhase academyPhase = AcademyPhase.enrolled,
  List<SemesterReportCard> reportCards = const [],
}) {
  return Character(
    id: 'acad_story_1',
    name: '루시안',
    raceId: 'human',
    classId: 'mage',
    age: age,
    month: month,
    day: 1,
    academyPhase: academyPhase,
    stats: const Stats(
      strength: 10,
      vitality: 10,
      dexterity: 12,
      intelligence: 10,
      wisdom: 8,
    ),
    mainStats: const [StatType.dexterity, StatType.intelligence],
    traitIds: const ['hard_worker'],
    socialStatus: socialStatus,
    relationships: relationships,
    academyTitles: academyTitles,
    reportCards: reportCards,
    createdAt: DateTime.utc(2026, 12, 30),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Entrance exam pinned to age 15', () {
    test('pins entrance exam at age 15 and forbids appearing at age 16', () async {
      final events = await ContentRepository().loadEvents();
      final exam = events.firstWhere(
        (e) => e.eventId == 'EVT_ACADEMY_ENTRANCE_EXAM_059',
      );
      expect(exam.yearMin, 15);
      expect(exam.yearMax, 15);
      expect(exam.deferrable, isFalse);

      final scheduler = EventScheduler(randomProvider: RandomProvider(1));
      expect(scheduler.isEligible(_makeStudent(age: 16), exam), isFalse);

      final service = YearlyProgressionService(scheduler: scheduler);
      final updated = service.completeAcademyPrologue(
        character: _makeStudent(age: 15),
        eventPool: events,
        skipped: true,
        overrideFirstYearCount: 1,
      );
      final examState = updated.eventStates.firstWhere(
        (s) => s.eventId == 'EVT_ACADEMY_ENTRANCE_EXAM_059',
      );
      expect(examState.status, EventStatus.requiredPending);
      expect(examState.appearedAtAge, 15);
    });
  });

  group('Affinity, social status, and graduation title perks', () {
    test('increases event check chance with positive NPC affinity and titles', () {
      final resolver = EventResolver(randomProvider: RandomProvider(1));
      final check = EventCheck(stat: StatType.intelligence, threshold: 10);
      final plain = _makeStudent();
      final friendly = _makeStudent(
        relationships: const {'npc_elena': 6, 'npc_aiden': 5},
        academyTitles: const {'title_promising_mage', 'title_valedictorian'},
      );

      expect(
        resolver.calculateSuccessChance(friendly, check),
        greaterThan(resolver.calculateSuccessChance(plain, check)),
      );
    });

    test('noble tea party outcomes diverge by socialStatus', () async {
      final events = await ContentRepository().loadEvents();
      final tea = events.firstWhere(
        (e) => e.eventId == 'EVT_ACADEMY_TEA_PARTY_087',
      );
      final attend = tea.choices.firstWhere(
        (c) => c.choiceId == 'attend_politely',
      );
      final resolver = EventResolver(randomProvider: RandomProvider(3));

      final lowResult = resolver.resolveChoice(
        character: _makeStudent(socialStatus: 0),
        event: tea,
        choice: attend,
      );
      final highResult = resolver.resolveChoice(
        character: _makeStudent(socialStatus: 5),
        event: tea,
        choice: attend,
      );

      expect(lowResult.outcome.outcomeId, 'tea_party_snubbed');
      expect(highResult.outcome.outcomeId, 'tea_party_respected');
    });

    test('social darling intercepts scams and popular student boosts affinity', () async {
      final events = await ContentRepository().loadEvents();
      final lostChild = events.firstWhere(
        (e) => e.eventId == 'EVT_DAILY_LOST_CHILD_070',
      );
      final guide = lostChild.choices.firstWhere(
        (c) => c.choiceId == 'guide_child',
      );

      var blockedCount = 0;
      for (var seed = 1; seed <= 80; seed++) {
        final res = EventResolver(randomProvider: RandomProvider(seed))
            .resolveChoice(
              character: _makeStudent(
                age: 22,
                academyPhase: AcademyPhase.graduated,
                academyTitles: const {'title_social_darling'},
              ),
              event: lostChild,
              choice: guide,
            );
        if (res.outcome.outcomeId.endsWith('_blocked')) {
          blockedCount++;
        }
      }
      expect(blockedCount, greaterThan(0));

      final popEvent = EventDefinition(
        eventId: 'EVT_POP_TEST',
        title: '인기인 테스트',
        description: '',
        category: EventCategory.daily,
        yearMin: 15,
        yearMax: 30,
        conditions: EventConditions(),
        weight: 10,
        deferrable: true,
        choices: [
          EventChoice(
            choiceId: 'chat',
            label: '대화',
            successOutcome: EventOutcome(
              outcomeId: 'ok',
              resultText: '좋았다.',
              effects: const [
                EventEffect(
                  type: EventEffectType.relationshipChange,
                  target: 'npc_elena',
                  value: 2,
                ),
              ],
            ),
          ),
        ],
        chronicleText: '',
      );
      final popResult = EventResolver(randomProvider: RandomProvider(1))
          .resolveChoice(
            character: _makeStudent(
              academyTitles: const {'title_popular_student'},
            ),
            event: popEvent,
            choice: popEvent.choices.single,
          );
      expect(popResult.character.relationships['npc_elena'], 3);
    });
  });

  group('Academy stories and graduation ceremony', () {
    test('separates semester/break stories, gates stages by conditions/cooldown, and supports overlapping titles', () {
      const service = AcademyStoryService();
      // 초기 조건(지위 0, 골드 0, 호감도 0)에서는 조건을 만족하는 스토리만 나타남
      final freshSpring = service.availableStagesFor(_makeStudent(month: 3));
      final breakStages = service.availableStagesFor(_makeStudent(month: 7));
      final lockedSpring = service.lockedStageTeasers(_makeStudent(month: 3));

      expect(freshSpring, isNotEmpty);
      expect(freshSpring.every((s) => !s.track.onlyOnBreak), isTrue);
      expect(breakStages, isNotEmpty);
      expect(breakStages.every((s) => s.track.onlyOnBreak), isTrue);
      expect(lockedSpring, isNotEmpty);

      // 사교계의 총아 2단계는 학년·지위·골드·호감도·대기 일수(28일) 모두 충족해야 해금됨
      final baseSocial = _makeStudent(
        age: 16,
        month: 4,
        socialStatus: 4,
        relationships: const {'npc_kyle': 3},
      ).copyWith(
        gold: 60,
        academyStorySteps: const {'story_social_darling': 1},
      );
      final dayCount = baseSocial.totalDaysElapsed;
      // 쿨다운 미달(5일 경과) 시 잠김
      final cooling = baseSocial.copyWith(
        academyStoryLastDay: {'story_social_darling': dayCount - 5},
      );
      expect(
        service
            .availableStagesFor(cooling)
            .any((s) => s.track.id == 'story_social_darling'),
        isFalse,
      );
      // 쿨다운 충족(30일 경과) 시 해금
      final ready = baseSocial.copyWith(
        academyStoryLastDay: {'story_social_darling': dayCount - 30},
      );
      expect(
        service
            .availableStagesFor(ready)
            .any((s) => s.track.id == 'story_social_darling'),
        isTrue,
      );

      final grad = _makeStudent(
        age: 20,
        academyPhase: AcademyPhase.graduated,
        academyTitles: const {
          'title_promising_mage',
          'title_social_darling',
          'title_hidden_hero',
        },
        reportCards: const [
          SemesterReportCard(
            reportKey: '15_spring_report',
            academyYear: 1,
            termLabel: '1학기',
            midScore: 92,
            finalExamScore: 94,
            statScore: 88,
            totalScore: 91.9,
            grade: 'A',
            goldDelta: 25,
            passionDelta: 8,
            socialDelta: 1,
            comment: '',
          ),
        ],
      );
      final eval = service.evaluateGraduation(grad);
      expect(eval.academicRank, '수석 졸업생');
      expect(
        eval.titles.map((t) => t.id),
        containsAll([
          'title_valedictorian',
          'title_promising_mage',
          'title_social_darling',
          'title_hidden_hero',
        ]),
      );
    });

    test('restores legacy character JSON without academy story/title fields', () {
      final json = _makeStudent().toJson()
        ..remove('academyStorySteps')
        ..remove('academyTitles')
        ..remove('graduationCeremonyDone');
      final restored = Character.fromJson(json);
      expect(restored.academyStorySteps, isEmpty);
      expect(restored.academyTitles, isEmpty);
      expect(restored.graduationCeremonyDone, isFalse);
    });
  });
}
