import '../config/game_config.dart';
import '../models/character.dart';
import '../models/stats.dart';
import 'academy_service.dart';
import 'random_provider.dart';

/// 주간 활동 유형.
enum WeeklyActivityType {
  growth('성장'),
  daily('일상'),
  longEvent('장기 사건'),
  course('수업'),
  breakFocus('방학');

  const WeeklyActivityType(this.label);

  final String label;
}

/// 주간 일정표에서 선택할 수 있는 활동 카드.
class WeeklyActivityOption {
  const WeeklyActivityOption({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.durationDays,
    this.primaryStat,
    this.secondaryStat,
    this.linkedEventId,
    this.isRequired = false,
    this.successChance = 0.56,
    this.codexHintId,
    this.codexHintCategory,
    this.goldRewardOnSuccess = 0,
  });

  final String id;
  final String title;
  final String description;
  final WeeklyActivityType type;
  final int durationDays;
  final StatType? primaryStat;
  final StatType? secondaryStat;
  final String? linkedEventId;
  final bool isRequired;
  final double successChance;
  final String? codexHintId;
  final String? codexHintCategory;
  final int goldRewardOnSuccess;
}

/// 주간 진행 도중 하루를 멈추고 고르게 만드는 사소한 돌발 선택지.
class MicroEventChoice {
  const MicroEventChoice({
    required this.id,
    required this.label,
    required this.resultText,
    this.statDeltas = const {},
    this.goldDelta = 0,
    this.itemAdd,
    this.socialDelta = 0,
  });

  final String id;
  final String label;
  final String resultText;
  final Map<StatType, double> statDeltas;
  final int goldDelta;
  final String? itemAdd;
  final int socialDelta;
}

/// 주간 타임라인 도중 발생하는 사소한 돌발 이벤트 (예: 유적에서 길 잃음 / 물건 발견).
class MicroEvent {
  const MicroEvent({
    required this.id,
    required this.title,
    required this.prompt,
    required this.choices,
  });

  final String id;
  final String title;
  final String prompt;
  final List<MicroEventChoice> choices;
}

/// 주간 타임라인의 하루 로그 항목.
class WeeklyDayStep {
  const WeeklyDayStep({
    required this.month,
    required this.day,
    required this.message,
    required this.activityTitle,
    this.activityType,
    this.isSuccess,
    this.microEvent,
    this.statDeltas = const {},
    this.goldDelta = 0,
    this.codexHintId,
    this.codexHintCategory,
  });

  final int month;
  final int day;
  final String message;
  final String activityTitle;
  final WeeklyActivityType? activityType;
  final bool? isSuccess;
  final MicroEvent? microEvent;
  final Map<StatType, double> statDeltas;
  final int goldDelta;
  final String? codexHintId;
  final String? codexHintCategory;
}

/// 1주(7일) 진행 시뮬레이션 결과 계획.
class WeeklySimulationPlan {
  WeeklySimulationPlan({
    required List<WeeklyDayStep> steps,
    required this.endAge,
    required this.endMonth,
    required this.endDay,
    required this.crossedYearBoundary,
    required this.enteredMarchNewYear,
    required List<String> linkedEventIds,
  }) : steps = List.unmodifiable(steps),
       linkedEventIds = List.unmodifiable(linkedEventIds);

  final List<WeeklyDayStep> steps;
  final int endAge;
  final int endMonth;
  final int endDay;
  final bool crossedYearBoundary;
  final bool enteredMarchNewYear;
  final List<String> linkedEventIds;
}

/// 매월 30일 기준 주간(7일) 일정 시뮬레이터 (성장/일상 배타 규칙 및 돌발 선택지 포함).
class WeeklySimulationService {
  WeeklySimulationService({RandomProvider? randomProvider})
    : _random = randomProvider ?? RandomProvider();

  final RandomProvider _random;

  static const List<WeeklyActivityOption> standardGrowthActivities = [
    WeeklyActivityOption(
      id: 'growth_dungeon',
      title: '던전 수련',
      description: '위험한 던전에서 실전을 치르며 힘(STR)·체력(VIT)을 키웁니다. (성공 시 대폭 상승)',
      type: WeeklyActivityType.growth,
      durationDays: 4,
      primaryStat: StatType.strength,
      secondaryStat: StatType.vitality,
      successChance: 0.50,
      goldRewardOnSuccess: 18,
    ),
    WeeklyActivityOption(
      id: 'growth_study',
      title: '심화 공부 · 마도 연구',
      description: '서고와 연구실에서 밤낮없이 지능(INT)을 갈고닦습니다.',
      type: WeeklyActivityType.growth,
      durationDays: 4,
      primaryStat: StatType.intelligence,
      secondaryStat: StatType.wisdom,
      successChance: 0.54,
    ),
    WeeklyActivityOption(
      id: 'growth_agility',
      title: '잠입 · 민첩 훈련',
      description: '장애물과 추적 훈련으로 민첩(DEX)을 극한까지 끌어올립니다.',
      type: WeeklyActivityType.growth,
      durationDays: 4,
      primaryStat: StatType.dexterity,
      secondaryStat: StatType.vitality,
      successChance: 0.54,
    ),
    WeeklyActivityOption(
      id: 'growth_prayer',
      title: '신전 기도 · 명상',
      description: '성당에서 깊은 수행으로 정신력(WIS)을 단련합니다.',
      type: WeeklyActivityType.growth,
      durationDays: 4,
      primaryStat: StatType.wisdom,
      secondaryStat: StatType.intelligence,
      successChance: 0.55,
    ),
  ];

  static const List<MicroEvent> _ruinMicroEvents = [
    MicroEvent(
      id: 'micro_ruin_item',
      title: '수상한 유물 발견',
      prompt: '무너진 유적 틈에서 붉게 빛나는 펜던트를 발견했다. 어떻게 할까?',
      choices: [
        MicroEventChoice(
          id: 'take_item',
          label: '조용히 챙긴다',
          resultText: '펜던트를 팔아 22G를 얻었지만 찜찜한 한기가 남았다.',
          goldDelta: 22,
          statDeltas: {StatType.wisdom: -0.2},
        ),
        MicroEventChoice(
          id: 'give_guard',
          label: '경비병에게 맡긴다',
          resultText: '성실한 태도를 인정받아 평판과 정신력이 소폭 올랐다.',
          socialDelta: 1,
          statDeltas: {StatType.wisdom: 0.4},
        ),
      ],
    ),
    MicroEvent(
      id: 'micro_ruin_lost',
      title: '유적에서 길을 잃다',
      prompt: '안개가 자욱한 석실 안에서 방향을 잃었다. 어느 길로 갈까?',
      choices: [
        MicroEventChoice(
          id: 'left_torch',
          label: '왼쪽 횃불이 흔들리는 길',
          resultText: '오래된 보급 흔적에서 약초 조각과 비상금을 챙겼다.',
          goldDelta: 14,
          statDeltas: {StatType.dexterity: 0.3},
        ),
        MicroEventChoice(
          id: 'right_wind',
          label: '오른쪽 바람 소리가 나는 길',
          resultText: '차가운 지하 바람을 뚫고 안전하게 출구를 찾았다.',
          statDeltas: {StatType.vitality: 0.3, StatType.wisdom: 0.3},
        ),
      ],
    ),
  ];

  static const List<MicroEvent> _growthMicroEvents = [
    MicroEvent(
      id: 'micro_dungeon_chest',
      title: '녹슨 보물상자',
      prompt: '수련 구석에서 자물쇠가 걸린 낡은 상자를 발견했다.',
      choices: [
        MicroEventChoice(
          id: 'open_chest',
          label: '열어본다',
          resultText: '먼지 사이에서 작은 회복 물약과 동전을 건졌다!',
          goldDelta: 16,
          itemAdd: 'healing_potion',
        ),
        MicroEventChoice(
          id: 'skip_chest',
          label: '함정일 수 있으니 수련에 집중한다',
          resultText: '흔들림 없는 집중력으로 기초가 한층 단단해졌다.',
          statDeltas: {StatType.vitality: 0.4, StatType.wisdom: 0.2},
        ),
      ],
    ),
    MicroEvent(
      id: 'micro_mentor_tip',
      title: '지나가던 선배의 조언',
      prompt: '휴식 중 베테랑 모험가가 당신의 호흡과 자세를 짚어 주었다.',
      choices: [
        MicroEventChoice(
          id: 'listen_tip',
          label: '겸허히 받아들여 교정한다',
          resultText: '오랜 버릇을 고쳐 몸이 한결 가벼워졌다.',
          statDeltas: {StatType.dexterity: 0.4, StatType.strength: 0.3},
        ),
        MicroEventChoice(
          id: 'keep_own',
          label: '내 방식대로 밀어붙인다',
          resultText: '고집스럽게 반복해 근력과 의지가 미세하게 올랐다.',
          statDeltas: {StatType.strength: 0.4},
        ),
      ],
    ),
  ];

  static const List<MicroEvent> _courseMicroEvents = [
    MicroEvent(
      id: 'micro_course_quiz',
      title: '교수의 기습 질문',
      prompt: '조는 척하던 찰나 교수님이 당신의 이름을 불렀다!',
      choices: [
        MicroEventChoice(
          id: 'answer_bold',
          label: '배운 대로 자신 있게 대답한다',
          resultText: '정확한 답변은 아니었지만 태도가 좋아 가산점을 받았다.',
          statDeltas: {StatType.intelligence: 0.4, StatType.wisdom: 0.2},
        ),
        MicroEventChoice(
          id: 'ask_peer',
          label: '옆자리 동기에게 슬쩍 눈빛을 보낸다',
          resultText: '무사히 위기를 넘겼지만 쑥스러움이 남았다.',
          statDeltas: {StatType.dexterity: 0.3},
        ),
      ],
    ),
    MicroEvent(
      id: 'micro_course_smoke',
      title: '실습실의 돌발 연기',
      prompt: '책상 위 플라스크에서 보랏빛 연기가 솟구치기 시작했다.',
      choices: [
        MicroEventChoice(
          id: 'cover_flask',
          label: '재빨리 덮개를 닫는다',
          resultText: '침착한 대처로 사고를 막아 교수님께 칭찬을 받았다.',
          statDeltas: {StatType.dexterity: 0.4},
          socialDelta: 1,
        ),
        MicroEventChoice(
          id: 'step_back',
          label: '일단 물러나 도움을 요청한다',
          resultText: '안전하게 대피해 다친 곳은 없었다.',
          statDeltas: {StatType.vitality: 0.3},
        ),
      ],
    ),
  ];

  static const List<MicroEvent> _dailyMicroEvents = [
    MicroEvent(
      id: 'micro_daily_pouch',
      title: '길가의 동전 주머니',
      prompt: '시장 골목에서 주인이 보이지 않는 동전 주머니를 보았다.',
      choices: [
        MicroEventChoice(
          id: 'return_pouch',
          label: '경비대에 맡긴다',
          resultText: '주인의 사례금 12G와 신뢰를 함께 얻었다.',
          goldDelta: 12,
          socialDelta: 1,
        ),
        MicroEventChoice(
          id: 'keep_pouch',
          label: '주위를 살피고 챙긴다',
          resultText: '20G를 얻었지만 마음이 편치 않다.',
          goldDelta: 20,
          statDeltas: {StatType.wisdom: -0.2},
        ),
      ],
    ),
  ];

  /// 선택지 간 충돌 여부 확인: 성장 활동과 일상 활동은 한 주에 함께 고를 수 없다.
  bool canSelectTogether(
    List<WeeklyActivityOption> selected,
    WeeklyActivityOption candidate,
  ) {
    if (selected.any((s) => s.id == candidate.id)) return true;
    if (selected.length >= GameConfig.maxWeeklyActivities) return false;

    final usedDays = selected.fold<int>(0, (sum, a) => sum + a.durationDays);
    if (usedDays + candidate.durationDays > GameConfig.daysPerWeek) {
      return false;
    }

    final hasGrowth = selected.any((s) => s.type == WeeklyActivityType.growth);
    final hasDaily = selected.any((s) => s.type == WeeklyActivityType.daily);
    if (candidate.type == WeeklyActivityType.growth && hasDaily) return false;
    if (candidate.type == WeeklyActivityType.daily && hasGrowth) return false;

    final hasFullWeek =
        selected.any((s) => s.durationDays >= GameConfig.daysPerWeek);
    if (hasFullWeek) return false;
    if (candidate.durationDays >= GameConfig.daysPerWeek &&
        selected.isNotEmpty) {
      return false;
    }

    return true;
  }

  /// 선택한 활동들을 7일(하루씩) 타임라인 시뮬레이션으로 펼쳐 생성한다.
  WeeklySimulationPlan simulateWeek({
    required Character character,
    required List<WeeklyActivityOption> chosenActivities,
  }) {
    final steps = <WeeklyDayStep>[];
    final linkedEventIds = <String>[];
    var age = character.age;
    var month = character.month;
    var day = character.day;
    var crossedYear = false;
    var enteredMarch = false;

    // 7일 일정 슬롯에 활동 배정
    final daySlots = <WeeklyActivityOption?>[];
    for (final act in chosenActivities) {
      if (act.linkedEventId != null && !linkedEventIds.contains(act.linkedEventId)) {
        linkedEventIds.add(act.linkedEventId!);
      }
      for (var d = 0; d < act.durationDays && daySlots.length < GameConfig.daysPerWeek; d++) {
        daySlots.add(act);
      }
    }
    while (daySlots.length < GameConfig.daysPerWeek) {
      daySlots.add(null);
    }

    var microEventCount = 0;
    for (var i = 0; i < GameConfig.daysPerWeek; i++) {
      final act = daySlots[i];
      final isFirstDayOfAct = act != null && (i == 0 || daySlots[i - 1]?.id != act.id);
      final isLastDayOfAct =
          act != null &&
          (i == GameConfig.daysPerWeek - 1 || daySlots[i + 1]?.id != act.id);

      MicroEvent? micro;
      if (act != null && microEventCount < 1 && !isFirstDayOfAct && _random.nextDouble() < 0.42) {
        micro = _pickMicroEvent(act.type);
        microEventCount++;
      } else if (act != null &&
          act.durationDays >= GameConfig.daysPerWeek &&
          i == 3 &&
          microEventCount < 1) {
        // 7일 장기 탐사는 4일차에 돌발 선택지를 안정적으로 1회 제공.
        micro = _pickMicroEvent(act.type);
        microEventCount++;
      }

      if (act == null) {
        steps.add(
          WeeklyDayStep(
            month: month,
            day: day,
            activityTitle: '휴식',
            message: '$month월 $day일 — ${character.name}은(는) 숨을 고르며 컨디션을 정비했다.',
          ),
        );
      } else if (isLastDayOfAct &&
          (act.type == WeeklyActivityType.growth ||
              act.type == WeeklyActivityType.course ||
              act.type == WeeklyActivityType.breakFocus)) {
        final success = _random.nextDouble() < act.successChance;
        final deltas = <StatType, double>{};
        if (act.primaryStat != null) {
          deltas[act.primaryStat!] = switch (act.type) {
            WeeklyActivityType.growth => success ? 1.5 : 0.3,
            WeeklyActivityType.course => success ? 1.0 : 0.25,
            WeeklyActivityType.breakFocus => success ? 1.6 : 0.4,
            _ => 0.0,
          };
        }
        if (act.secondaryStat != null) {
          deltas[act.secondaryStat!] = success ? 0.5 : 0.1;
        }
        final goldGain = success ? act.goldRewardOnSuccess : 0;
        final resultWord = success ? '성공' : '아쉬운 실패';
        steps.add(
          WeeklyDayStep(
            month: month,
            day: day,
            activityTitle: act.title,
            activityType: act.type,
            isSuccess: success,
            microEvent: micro,
            statDeltas: deltas,
            goldDelta: goldGain,
            codexHintId: success ? act.codexHintId : null,
            codexHintCategory: success ? act.codexHintCategory : null,
            message:
                '$month월 $day일 — ${character.name}은(는) [${act.title}]을(를) 마쳤다! ($resultWord)',
          ),
        );
      } else {
        final flavor = _dayFlavor(act, character.name);
        steps.add(
          WeeklyDayStep(
            month: month,
            day: day,
            activityTitle: act.title,
            activityType: act.type,
            microEvent: micro,
            message: '$month월 $day일 — $flavor',
          ),
        );
      }

      // 날짜 1일 전진 (매월 30일 기준)
      day++;
      if (day > GameConfig.daysPerMonth) {
        day = 1;
        month++;
        if (month > GameConfig.monthsPerYear) {
          month = 1;
          age++;
          crossedYear = true;
        }
        if (month == GameConfig.academyStartMonth) {
          enteredMarch = true;
        }
      }
    }

    return WeeklySimulationPlan(
      steps: steps,
      endAge: age,
      endMonth: month,
      endDay: day,
      crossedYearBoundary: crossedYear,
      enteredMarchNewYear: enteredMarch,
      linkedEventIds: linkedEventIds,
    );
  }

  /// 아카데미 시간표 과목들을 이번 주 활동 카드로 변환한다.
  List<WeeklyActivityOption> buildCourseOptions(
    Character character,
    AcademyService academyService,
  ) {
    final options = <WeeklyActivityOption>[];
    for (final courseId in character.timetableCourseIds) {
      final course = academyService.findCourse(courseId);
      if (course == null) continue;
      options.add(
        WeeklyActivityOption(
          id: course.id,
          title: course.title,
          description: course.description,
          type: WeeklyActivityType.course,
          durationDays: 2,
          primaryStat: course.primaryStat,
          secondaryStat: course.secondaryStat,
          successChance: course.successChance,
          codexHintId: course.codexHintId,
          codexHintCategory: course.codexHintCategory,
          goldRewardOnSuccess: course.goldRewardOnSuccess,
        ),
      );
    }
    return options;
  }

  MicroEvent _pickMicroEvent(WeeklyActivityType type) {
    final pool = switch (type) {
      WeeklyActivityType.longEvent => _ruinMicroEvents,
      WeeklyActivityType.growth || WeeklyActivityType.breakFocus =>
        _growthMicroEvents,
      WeeklyActivityType.course => _courseMicroEvents,
      WeeklyActivityType.daily => _dailyMicroEvents,
    };
    return _random.pickOne(pool);
  }

  String _dayFlavor(WeeklyActivityOption act, String name) {
    return switch (act.type) {
      WeeklyActivityType.longEvent =>
        '$name은(는) [${act.title}]의 단서를 좇아 깊은 곳을 조사하고 있다.',
      WeeklyActivityType.growth =>
        '$name은(는) [${act.title}]에 온몸을 던져 땀을 흘리고 있다.',
      WeeklyActivityType.course =>
        '$name은(는) [${act.title}] 강의에 집중하며 필기를 이어갔다.',
      WeeklyActivityType.breakFocus =>
        '$name은(는) 방학 동안 [${act.title}]에 몰두하고 있다.',
      WeeklyActivityType.daily =>
        '$name은(는) [${act.title}] 일을 차분히 처리하고 있다.',
    };
  }
}
