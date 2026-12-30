import 'package:ethernia/domain/config/game_config.dart';
import 'package:ethernia/domain/models/character.dart';
import 'package:ethernia/domain/models/monster.dart';
import 'package:ethernia/domain/models/stats.dart';
import 'package:ethernia/domain/services/academy_service.dart';
import 'package:ethernia/domain/services/battle_resolver.dart';
import 'package:ethernia/domain/services/job_advancement_service.dart';
import 'package:ethernia/domain/services/random_provider.dart';
import 'package:ethernia/domain/services/weekly_simulation_service.dart';
import 'package:ethernia/features/yearly_progress/weekly_timeline_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Character _makeChar({
  int age = 15,
  int month = 3,
  int day = 1,
  String classId = 'warrior',
  AcademyPhase academyPhase = AcademyPhase.enrolled,
  Stats stats = const Stats(
    strength: 12,
    vitality: 10,
    dexterity: 10,
    intelligence: 10,
    wisdom: 10,
  ),
  String? promotedClassId,
  String? activePromotionQuestId,
  int? promotionStartedDayCount,
  double? promotionTargetStatValue,
}) {
  return Character(
    id: 'cal_test',
    name: '카엘',
    raceId: 'human',
    classId: classId,
    age: age,
    month: month,
    day: day,
    academyPhase: academyPhase,
    stats: stats,
    mainStats: const [StatType.strength, StatType.vitality],
    traitIds: const ['hard_worker'],
    promotedClassId: promotedClassId,
    activePromotionQuestId: activePromotionQuestId,
    promotionStartedDayCount: promotionStartedDayCount,
    promotionTargetStatValue: promotionTargetStatValue,
    createdAt: DateTime.utc(2026, 12, 30),
  );
}

void main() {
  group('Age-based monster scaling', () {
    test('scales monster stats upward as character ages', () {
      const base = MonsterDefinition(
        id: 'forest_slime',
        name: '숲 슬라임',
        description: '',
        tier: 1,
        hp: 44,
        attack: 11,
        defense: 6,
        speed: 7,
        goldReward: 18,
        codexEntryId: 'monster_forest_slime',
      );
      final at15 = base.scaledForAge(15);
      final at25 = base.scaledForAge(25);
      final at45 = base.scaledForAge(45);

      expect(at15.hp, 44);
      expect(at25.hp, greaterThan(at15.hp));
      expect(at45.hp, greaterThan(at25.hp));
      expect(at45.attack, greaterThan(at25.attack));
      expect(at45.defense, greaterThan(at25.defense));

      final youngBattle = BattleResolver(randomProvider: RandomProvider(1))
          .resolveBattle(character: _makeChar(age: 15), monster: base);
      final olderBattle = BattleResolver(randomProvider: RandomProvider(1))
          .resolveBattle(character: _makeChar(age: 45), monster: base);
      expect(
        olderBattle.monster.hp,
        greaterThan(youngBattle.monster.hp),
      );
    });
  });

  group('Job advancement quest', () {
    test('starts mandatory quest, requires time + stat, and boosts combat', () {
      const service = JobAdvancementService();
      final readyToStart = _makeChar(
        age: 20,
        academyPhase: AcademyPhase.graduated,
        stats: const Stats(
          strength: 18,
          vitality: 12,
          dexterity: 10,
          intelligence: 10,
          wisdom: 10,
        ),
      );

      expect(service.shouldStartPromotionQuest(readyToStart), isTrue);
      final started = service.startPromotionQuest(readyToStart);
      expect(started.activePromotionQuestId, 'promo_warrior_knight');
      expect(started.promotionTargetStatValue, 24.0);
      expect(service.isReadyToCompletePromotion(started), isFalse);

      // 능력치만 채우고 최소 기간 미충족 시 완료 불가
      final statOnly = started.copyWith(
        stats: const Stats(
          strength: 25,
          vitality: 12,
          dexterity: 10,
          intelligence: 10,
          wisdom: 10,
        ),
      );
      expect(service.isReadyToCompletePromotion(statOnly), isFalse);

      // 기간만 충족하고 능력치 미달 시 완료 불가
      final timeOnly = started.copyWith(month: 6, day: 1);
      expect(service.isReadyToCompletePromotion(timeOnly), isFalse);

      // 둘 다 충족 시 완료 가능
      final bothMet = statOnly.copyWith(month: 6, day: 1);
      expect(service.isReadyToCompletePromotion(bothMet), isTrue);

      final promoted = service.completePromotion(bothMet);
      expect(promoted.promotedClassId, 'kingdom_knight');
      expect(promoted.activePromotionQuestId, isNull);
      expect(promoted.socialStatus, greaterThan(bothMet.socialStatus));
      expect(promoted.stats.getValue(StatType.strength), closeTo(26.5, 1e-9));

      // 전직 후 전투력 향상 확인
      const testMob = MonsterDefinition(
        id: 'orc_warrior',
        name: '오크 전사',
        description: '',
        tier: 2,
        hp: 145,
        attack: 28,
        defense: 15,
        speed: 10,
        goldReward: 55,
        codexEntryId: 'monster_orc_warrior',
      );
      final beforeDmg = BattleResolver(randomProvider: RandomProvider(3))
          .resolveBattle(character: bothMet, monster: testMob)
          .logs
          .where((l) => l.actionType == BattleActionType.playerAttack)
          .first
          .damage;
      final afterDmg = BattleResolver(randomProvider: RandomProvider(3))
          .resolveBattle(character: promoted, monster: testMob)
          .logs
          .where((l) => l.actionType == BattleActionType.playerAttack)
          .first
          .damage;
      expect(afterDmg, greaterThanOrEqualTo(beforeDmg));
    });
  });

  group('30-day calendar & weekly simulation', () {
    test('crosses month, year, and March school-year boundaries cleanly', () {
      final service = WeeklySimulationService(randomProvider: RandomProvider(1));

      final crossMonth = service.simulateWeek(
        character: _makeChar(age: 15, month: 3, day: 28),
        chosenActivities: const [],
      );
      expect(crossMonth.endMonth, 4);
      expect(crossMonth.endDay, 5);
      expect(crossMonth.crossedYearBoundary, isFalse);

      final crossYear = service.simulateWeek(
        character: _makeChar(age: 15, month: 12, day: 28),
        chosenActivities: const [],
      );
      expect(crossYear.endAge, 16);
      expect(crossYear.endMonth, 1);
      expect(crossYear.endDay, 5);
      expect(crossYear.crossedYearBoundary, isTrue);

      final crossMarch = service.simulateWeek(
        character: _makeChar(age: 16, month: 2, day: 28),
        chosenActivities: const [],
      );
      expect(crossMarch.endMonth, 3);
      expect(crossMarch.enteredMarchNewYear, isTrue);
    });

    test('enforces exclusive growth vs daily and 7-day long event rules', () {
      final service = WeeklySimulationService(randomProvider: RandomProvider(2));
      const growth = WeeklyActivityOption(
        id: 'growth_dungeon',
        title: '던전 수련',
        description: '',
        type: WeeklyActivityType.growth,
        durationDays: 4,
      );
      const daily = WeeklyActivityOption(
        id: 'evt_daily',
        title: '마을 심부름',
        description: '',
        type: WeeklyActivityType.daily,
        durationDays: 3,
      );
      const longEvt = WeeklyActivityOption(
        id: 'evt_ruin',
        title: '유적 조사',
        description: '',
        type: WeeklyActivityType.longEvent,
        durationDays: GameConfig.daysPerWeek,
      );

      expect(service.canSelectTogether([growth], daily), isFalse);
      expect(service.canSelectTogether([daily], growth), isFalse);
      expect(service.canSelectTogether([longEvt], daily), isFalse);
      expect(service.canSelectTogether([daily], longEvt), isFalse);
      expect(service.canSelectTogether(const [], longEvt), isTrue);
    });

    test('growth activities award large gain on success and small gain on failure', () {
      final outcomes = <double>{};
      for (var seed = 1; seed <= 30; seed++) {
        final service = WeeklySimulationService(
          randomProvider: RandomProvider(seed),
        );
        final plan = service.simulateWeek(
          character: _makeChar(age: 20, academyPhase: AcademyPhase.graduated),
          chosenActivities: const [
            WeeklyActivityOption(
              id: 'growth_dungeon',
              title: '던전 수련',
              description: '',
              type: WeeklyActivityType.growth,
              durationDays: 4,
              primaryStat: StatType.strength,
              successChance: 0.5,
            ),
          ],
        );
        for (final step in plan.steps) {
          if (step.statDeltas.containsKey(StatType.strength)) {
            outcomes.add(step.statDeltas[StatType.strength]!);
          }
        }
      }
      expect(outcomes, contains(1.5));
      expect(outcomes, contains(0.3));
    });
  });

  group('Academy terms, festivals, and legacy JSON', () {
    test('maps months to terms and returns March Spring Ball festival', () {
      const academy = AcademyService();
      expect(_makeChar(month: 3).academyTerm, AcademyTerm.springSemester);
      expect(_makeChar(month: 7).academyTerm, AcademyTerm.summerBreak);
      expect(_makeChar(month: 10).academyTerm, AcademyTerm.fallSemester);
      expect(_makeChar(month: 1).academyTerm, AcademyTerm.winterBreak);

      final marchFest = academy.pendingFestivalFor(_makeChar(month: 3));
      expect(marchFest?.title, '3월의 봄 무도회');
      expect(academy.newSchoolYearBanner(2), contains('2학년'));
    });

    test('restores legacy character JSON without calendar/promotion fields', () {
      final json = _makeChar().toJson()
        ..remove('month')
        ..remove('day')
        ..remove('timetableCourseIds')
        ..remove('timetableTermKey')
        ..remove('promotedClassId');
      final restored = Character.fromJson(json);
      expect(restored.month, GameConfig.academyStartMonth);
      expect(restored.day, 1);
      expect(restored.timetableCourseIds, isEmpty);
      expect(restored.promotedClassId, isNull);
    });
  });

  group('WeeklyTimelineView widget', () {
    testWidgets('plays days, pauses on micro event, and completes after choice', (
      WidgetTester tester,
    ) async {
      const micro = MicroEvent(
        id: 'm1',
        title: '유적에서 길을 잃다',
        prompt: '어느 길로 갈까?',
        choices: [
          MicroEventChoice(
            id: 'left',
            label: '왼쪽 횃불 길',
            resultText: '보급 흔적을 찾았다.',
            goldDelta: 14,
          ),
        ],
      );
      final plan = WeeklySimulationPlan(
        steps: const [
          WeeklyDayStep(
            month: 3,
            day: 1,
            activityTitle: '유적 조사',
            message: '3월 1일 — 카엘은(는) 유적 조사에 나섰다.',
          ),
          WeeklyDayStep(
            month: 3,
            day: 2,
            activityTitle: '유적 조사',
            message: '3월 2일 — 카엘은(는) 깊은 복도로 향했다.',
            microEvent: micro,
          ),
        ],
        endAge: 15,
        endMonth: 3,
        endDay: 3,
        crossedYearBoundary: false,
        enteredMarchNewYear: false,
        linkedEventIds: const [],
      );

      List<MicroEventChoice>? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WeeklyTimelineView(
                characterName: '카엘',
                plan: plan,
                dayDuration: const Duration(milliseconds: 200),
                onFinish: (choices) => picked = choices,
              ),
            ),
          ),
        ),
      );

      expect(find.text('3월 1일 · 유적 조사'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('돌발 이벤트 · 유적에서 길을 잃다'), findsOneWidget);

      await tester.tap(find.text('왼쪽 횃불 길'));
      await tester.pump();
      expect(find.text('주간 결과 확인'), findsOneWidget);

      await tester.tap(find.text('주간 결과 확인'));
      await tester.pump();
      expect(picked, isNotNull);
      expect(picked!.single.id, 'left');
    });
  });

  group('Passion, burnout, campus events, exams, and report cards', () {
    test('maps exact class primary and secondary exam stats', () {
      const academy = AcademyService();
      expect(
        academy.examStatsForClass('warrior'),
        (primary: StatType.strength, secondary: StatType.vitality),
      );
      expect(
        academy.examStatsForClass('mage'),
        (primary: StatType.dexterity, secondary: StatType.intelligence),
      );
      expect(
        academy.examStatsForClass('engineer'),
        (primary: StatType.intelligence, secondary: StatType.dexterity),
      );
      expect(
        academy.examStatsForClass('cleric'),
        (primary: StatType.wisdom, secondary: StatType.vitality),
      );
    });

    test('adjusts course success chance by passion and provides rotating campus activities', () {
      final weekly = WeeklySimulationService(randomProvider: RandomProvider(5));
      final highChance = weekly.effectiveSuccessChance(0.60, 90);
      final midChance = weekly.effectiveSuccessChance(0.60, 50);
      final lowChance = weekly.effectiveSuccessChance(0.60, 20);

      expect(highChance, greaterThan(midChance));
      expect(midChance, greaterThan(lowChance));

      final options = weekly.buildCampusOptions(_makeChar(month: 3, day: 1));
      expect(options.length, 4);
      expect(options.last.id, 'campus_dorm_rest');
      expect(options.last.passionDelta, GameConfig.passionRestRecovery);
    });

    test('burnout skips 30 days, recovers passion to 55, and fails exams passed', () {
      final weekly = WeeklySimulationService(randomProvider: RandomProvider(2));
      final exhausted = _makeChar(age: 15, month: 3, day: 20).copyWith(
        passion: 18,
      );

      final result = weekly.applyBurnoutPenalty(exhausted);
      expect(result.character.month, 4);
      expect(result.character.day, 20);
      expect(result.character.passion, GameConfig.burnoutRecoveredPassion);
      expect(result.character.examScores.containsKey('15_spring_mid'), isTrue);
      expect(result.character.examScores['15_spring_mid']!, lessThan(35));
      expect(result.failedExamTitles, isNotEmpty);
    });

    test('computes A+ through F grades from exams and class stats', () {
      const academy = AcademyService();
      final highChar = _makeChar(
        classId: 'mage',
        month: 7,
        stats: const Stats(
          strength: 8,
          vitality: 10,
          dexterity: 18,
          intelligence: 18,
          wisdom: 10,
        ),
      );
      final highCard = academy.calculateReportCard(
        character: highChar,
        reportKey: '15_spring_report',
        academyYear: 1,
        termLabel: '1학기',
        midScore: 95,
        finalExamScore: 96,
      );
      expect(highCard.grade, 'A+');
      expect(highCard.goldDelta, 40);

      final lowChar = _makeChar(
        classId: 'mage',
        month: 7,
        stats: const Stats(
          strength: 10,
          vitality: 10,
          dexterity: 6,
          intelligence: 6,
          wisdom: 10,
        ),
      );
      final lowCard = academy.calculateReportCard(
        character: lowChar,
        reportKey: '15_spring_report',
        academyYear: 1,
        termLabel: '1학기',
        midScore: 22,
        finalExamScore: 25,
      );
      expect(lowCard.grade, 'F');
      expect(lowCard.socialDelta, -1);

      // 방학(7월) 진입 시 미공개 성적표 감지
      final withExams = highChar.copyWith(
        examScores: const {'15_spring_mid': 88, '15_spring_final': 90},
      );
      final pending = academy.pendingReportCardFor(withExams);
      expect(pending, isNotNull);
      expect(pending!.termLabel, '1학기');
    });

    test('micro event choices produce varied good and bad outcomes randomly', () {
      final results = <String>{};
      final coverChoice = const MicroEventChoice(
        id: 'cover_flask',
        label: '재빨리 덮개를 닫는다',
        resultText: '',
        outcomes: [
          MicroEventOutcome(
            resultText: '칭찬을 받았다!',
            weight: 50,
            passionDelta: 6,
            socialDelta: 1,
          ),
          MicroEventOutcome(
            resultText: '손등을 데고 혼났다!',
            weight: 50,
            passionDelta: -8,
            socialDelta: -1,
          ),
        ],
      );
      for (var seed = 1; seed <= 40; seed++) {
        final svc = WeeklySimulationService(
          randomProvider: RandomProvider(seed),
        );
        results.add(svc.resolveMicroChoice(coverChoice).resultText);
      }
      expect(results, contains('칭찬을 받았다!'));
      expect(results, contains('손등을 데고 혼났다!'));
    });

    test('provides major professor visits and triggers course NPC and generic micro-events', () {
      final weekly = WeeklySimulationService(randomProvider: RandomProvider(1));
      final warriorOptions = weekly.buildAcademyCampusOptions(
        _makeChar(classId: 'warrior', month: 3, day: 1),
      );
      expect(warriorOptions.any((o) => o.id == 'campus_visit_garen'), isTrue);
      expect(warriorOptions.last.id, 'campus_dorm_rest');
      expect(warriorOptions.length, 6);

      final mageOptions = weekly.buildAcademyCampusOptions(
        _makeChar(classId: 'mage', month: 3, day: 1),
      );
      expect(mageOptions.any((o) => o.id == 'campus_visit_seria'), isTrue);

      final seenMicroIds = <String>{};
      final sawNpcAffinity = <String>{};
      for (var seed = 1; seed <= 60; seed++) {
        final svc = WeeklySimulationService(
          randomProvider: RandomProvider(seed),
        );
        final plan = svc.simulateWeek(
          character: _makeChar(classId: 'warrior', month: 3, day: 1),
          chosenActivities: const [
            WeeklyActivityOption(
              id: 'course_sword',
              title: '검술학 실습',
              description: '',
              type: WeeklyActivityType.course,
              durationDays: 3,
              primaryStat: StatType.strength,
            ),
          ],
        );
        for (final step in plan.steps) {
          final micro = step.microEvent;
          if (micro == null) continue;
          seenMicroIds.add(micro.id);
          for (final choice in micro.choices) {
            final resolved = svc.resolveMicroChoice(choice);
            sawNpcAffinity.addAll(resolved.relationshipDeltas.keys);
          }
        }
      }
      expect(
        seenMicroIds.any(
          (id) => id == 'micro_sword_garen' || id == 'micro_sword_elena',
        ),
        isTrue,
      );
      expect(
        seenMicroIds.any(
          (id) =>
              id == 'micro_course_drowsy' ||
              id == 'micro_course_quiz' ||
              id == 'micro_course_smoke',
        ),
        isTrue,
      );
      expect(sawNpcAffinity.contains('npc_garen') || sawNpcAffinity.contains('npc_elena'), isTrue);
    });

    test('restores legacy character JSON without passion or exam fields', () {
      final json = _makeChar().toJson()
        ..remove('passion')
        ..remove('examScores')
        ..remove('reportCards')
        ..remove('shownReportTermKeys')
        ..remove('burnedOutExamKeys');
      final restored = Character.fromJson(json);
      expect(restored.passion, GameConfig.initialPassion);
      expect(restored.examScores, isEmpty);
      expect(restored.reportCards, isEmpty);
    });
  });
}
