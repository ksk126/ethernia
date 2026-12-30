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

    test('completes entrance exam inside tutorial and prevents colliding required events', () async {
      final events = await ContentRepository().loadEvents();
      final dwornell = events.firstWhere(
        (e) => e.eventId == 'EVT_ACADEMY_PROF_DWORNELL_053',
      );
      expect(dwornell.deferrable, isTrue);

      // 튜토리얼로 입학 시험까지 완료한 경우: 입학 시험은 completed, 1주차 추가 필수 사건 없음
      final codexNotices = <CodexUnlockNotice>[];
      for (var seed = 1; seed <= 30; seed++) {
        final service = YearlyProgressionService(
          scheduler: EventScheduler(randomProvider: RandomProvider(seed)),
        );
        final afterTutorial = service.completeAcademyPrologue(
          character: _makeStudent(age: 15),
          eventPool: events,
          skipped: false,
          entranceExamChoiceId: 'exam_rescue',
          outExamCodexUnlocks: seed == 1 ? codexNotices : null,
          overrideFirstYearCount: 3,
        );
        final examState = afterTutorial.eventStates.firstWhere(
          (s) => s.eventId == 'EVT_ACADEMY_ENTRANCE_EXAM_059',
        );
        expect(examState.status, EventStatus.completed);
        expect(afterTutorial.flags, contains('academy_exam_completed'));
        final reqCount = afterTutorial.eventStates
            .where((s) => s.status == EventStatus.requiredPending)
            .length;
        expect(reqCount, 0);
      }
      expect(codexNotices.any((n) => n.entryId == 'npc_elena'), isTrue);

      // 스킵해서 입학 시험이 requiredPending으로 남더라도 다른 필수 사건이 함께 뜨지 않음
      for (var seed = 1; seed <= 30; seed++) {
        final service = YearlyProgressionService(
          scheduler: EventScheduler(randomProvider: RandomProvider(seed)),
        );
        final afterSkip = service.completeAcademyPrologue(
          character: _makeStudent(age: 15),
          eventPool: events,
          skipped: true,
          overrideFirstYearCount: 3,
        );
        final reqCount = afterSkip.eventStates
            .where((s) => s.status == EventStatus.requiredPending)
            .length;
        expect(reqCount, 1);
      }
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
    test('every title track requires 4-5 gated stages, supports cooldowns, and grants no freebie graduation titles', () {
      const service = AcademyStoryService();

      // 모든 칭호 부여 아카데미 스토리는 반드시 4단계 이상이어야 하며, 방학 스토리는 즉시 칭호를 주지 않는다.
      for (final track in AcademyStoryService.tracks) {
        if (track.grantTitleId != null) {
          expect(
            track.stages.length,
            greaterThanOrEqualTo(4),
            reason: '${track.id} must have >= 4 stages before granting title',
          );
        } else {
          expect(track.onlyOnBreak, isTrue);
        }
      }

      // 초기 상태에서는 학기/방학 분리 및 잠긴 조건 안내가 정상 작동
      final freshSpring = service.availableStagesFor(_makeStudent(month: 3));
      final lockedSpring = service.lockedStageTeasers(_makeStudent(month: 3));
      expect(freshSpring.every((s) => !s.track.onlyOnBreak), isTrue);
      expect(lockedSpring, isNotEmpty);

      // 수석 졸업생 4단계 중 3단계까지만 끝낸 경우 아직 칭호 없음
      final valedictorianBeforeFinal = _makeStudent(
        age: 17,
        month: 6,
        socialStatus: 2,
        relationships: const {'npc_rival': 2},
      ).copyWith(
        stats: const Stats(
          strength: 10,
          vitality: 10,
          dexterity: 12,
          intelligence: 17,
          wisdom: 14,
        ),
        academyStorySteps: const {'story_valedictorian': 3},
      );
      final dCount = valedictorianBeforeFinal.totalDaysElapsed;
      // 대기 일수(75일) 미충족 시 4단계 잠김
      expect(
        service
            .availableStagesFor(
              valedictorianBeforeFinal.copyWith(
                academyStoryLastDay: {'story_valedictorian': dCount - 20},
              ),
            )
            .any((s) => s.track.id == 'story_valedictorian'),
        isFalse,
      );
      // 대기 일수(75일+) 충족 시 4단계 해금
      expect(
        service
            .availableStagesFor(
              valedictorianBeforeFinal.copyWith(
                academyStoryLastDay: {'story_valedictorian': dCount - 80},
              ),
            )
            .any((s) => s.track.id == 'story_valedictorian'),
        isTrue,
      );

      // 아무 스토리도 끝내지 못한 첫 플레이는 칭호 0개 · 평범한 졸업생!
      final plainGrad = service.evaluateGraduation(
        _makeStudent(
          age: 20,
          academyPhase: AcademyPhase.graduated,
        ),
      );
      expect(plainGrad.academicRank, '평범한 졸업생');
      expect(plainGrad.titles, isEmpty);

      // 모든 챕터를 완수한 칭호들은 중복 보유되어 졸업식에 함께 표시됨
      final multiGrad = service.evaluateGraduation(
        _makeStudent(
          age: 20,
          academyPhase: AcademyPhase.graduated,
          academyTitles: const {
            'title_valedictorian',
            'title_promising_mage',
            'title_social_darling',
            'title_hidden_hero',
          },
        ),
      );
      expect(multiGrad.academicRank, '수석 졸업생');
      expect(
        multiGrad.titles.map((t) => t.id),
        containsAll([
          'title_valedictorian',
          'title_promising_mage',
          'title_social_darling',
          'title_hidden_hero',
        ]),
      );
    });

    test('hides other classes major tracks from warrior while keeping shared tracks', () {
      const service = AcademyStoryService();
      final warrior = _makeStudent(month: 3).copyWith(
        classId: 'warrior',
        stats: const Stats(
          strength: 12,
          vitality: 12,
          dexterity: 12,
          intelligence: 12,
          wisdom: 12,
        ),
      );
      final availableIds = service
          .availableStagesFor(warrior)
          .map((e) => e.track.id)
          .toSet();
      final lockedIds = service
          .lockedStageTeasers(warrior)
          .map((e) => e.track.id)
          .toSet();

      for (final otherMajor in [
        'story_promising_mage',
        'story_promising_engineer',
        'story_promising_cleric',
      ]) {
        expect(availableIds, isNot(contains(otherMajor)));
        expect(lockedIds, isNot(contains(otherMajor)));
      }
    });

    test('gates stage 1 of academy stories until prerequisites are earned', () {
      const service = AcademyStoryService();
      final newcomer = _makeStudent(month: 3);
      // 갓 입학한 신입생은 즉시 열린 스토리가 없어야 한다.
      expect(service.availableStagesFor(newcomer), isEmpty);

      // 교수의 총애: 레온하르트 호감도 4 + 지혜 11 이상일 때 열림
      final scholar = newcomer.copyWith(
        stats: const Stats(
          strength: 10,
          vitality: 10,
          dexterity: 10,
          intelligence: 10,
          wisdom: 11,
        ),
        relationships: const {'npc_leonhardt': 3},
      );
      expect(
        service
            .availableStagesFor(scholar)
            .any((e) => e.track.id == 'story_disciple'),
        isFalse,
      );
      final scholarUnlocked = scholar.copyWith(
        relationships: const {'npc_leonhardt': 4},
      );
      expect(
        service
            .availableStagesFor(scholarUnlocked)
            .any((e) => e.track.id == 'story_disciple'),
        isTrue,
      );

      // 명문가의 인연: 지위 3 + 카일 호감도 2 이상일 때 열림
      final nobleLow = newcomer.copyWith(
        socialStatus: 2,
        relationships: const {'npc_kyle': 2},
      );
      expect(
        service
            .availableStagesFor(nobleLow)
            .any((e) => e.track.id == 'story_noble_patron'),
        isFalse,
      );
      final nobleHigh = nobleLow.copyWith(socialStatus: 3);
      expect(
        service
            .availableStagesFor(nobleHigh)
            .any((e) => e.track.id == 'story_noble_patron'),
        isTrue,
      );

      // 아카데미의 해결사: 문제를 처음 해결해야 열림
      expect(
        service
            .availableStagesFor(newcomer)
            .any((e) => e.track.id == 'story_problem_solver'),
        isFalse,
      );
      final solver = newcomer.copyWith(
        flags: const {'academy_problem_solved'},
      );
      expect(
        service
            .availableStagesFor(solver)
            .any((e) => e.track.id == 'story_problem_solver'),
        isTrue,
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
