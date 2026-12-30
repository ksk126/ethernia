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
  academyStory('아카데미 스토리'),
  social('사교 · 교내'),
  rest('휴식'),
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
    this.linkedStoryTrackId,
    this.linkedStoryStageIndex,
    this.isRequired = false,
    this.successChance = 0.56,
    this.passionDelta = 0,
    this.socialDeltaOnSuccess = 0,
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
  final String? linkedStoryTrackId;
  final int? linkedStoryStageIndex;
  final bool isRequired;
  final double successChance;
  final int passionDelta;
  final int socialDeltaOnSuccess;
  final String? codexHintId;
  final String? codexHintCategory;
  final int goldRewardOnSuccess;
}

/// 돌발 이벤트 선택지가 랜덤으로 가질 수 있는 개별 결과(성공·실패·변수).
class MicroEventOutcome {
  const MicroEventOutcome({
    required this.resultText,
    this.weight = 50,
    this.statDeltas = const {},
    this.goldDelta = 0,
    this.passionDelta = 0,
    this.itemAdd,
    this.socialDelta = 0,
  });

  final String resultText;
  final int weight;
  final Map<StatType, double> statDeltas;
  final int goldDelta;
  final int passionDelta;
  final String? itemAdd;
  final int socialDelta;
}

/// 주간 진행 도중 하루를 멈추고 고르게 만드는 사소한 돌발 선택지.
class MicroEventChoice {
  const MicroEventChoice({
    required this.id,
    required this.label,
    required this.resultText,
    this.statDeltas = const {},
    this.goldDelta = 0,
    this.passionDelta = 0,
    this.itemAdd,
    this.socialDelta = 0,
    this.outcomes = const [],
  });

  final String id;
  final String label;
  final String resultText;
  final Map<StatType, double> statDeltas;
  final int goldDelta;
  final int passionDelta;
  final String? itemAdd;
  final int socialDelta;
  final List<MicroEventOutcome> outcomes;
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
    this.passionDelta = 0,
    this.socialDelta = 0,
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
  final int passionDelta;
  final int socialDelta;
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
    this.totalPassionDelta = 0,
    List<String> linkedEventIds = const [],
    List<({String trackId, int stageIndex})> linkedAcademyStories = const [],
  }) : steps = List.unmodifiable(steps),
       linkedEventIds = List.unmodifiable(linkedEventIds),
       linkedAcademyStories = List.unmodifiable(linkedAcademyStories);

  final List<WeeklyDayStep> steps;
  final int endAge;
  final int endMonth;
  final int endDay;
  final bool crossedYearBoundary;
  final bool enteredMarchNewYear;
  final int totalPassionDelta;
  final List<String> linkedEventIds;
  final List<({String trackId, int stageIndex})> linkedAcademyStories;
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
      passionDelta: -GameConfig.passionCostPerGrowth,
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
      passionDelta: -GameConfig.passionCostPerGrowth,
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
      passionDelta: -GameConfig.passionCostPerGrowth,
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
      passionDelta: -GameConfig.passionCostPerGrowth,
    ),
  ];

  static const List<WeeklyActivityOption> _campusPool = [
    WeeklyActivityOption(
      id: 'campus_cafe',
      title: '학생 휴게실 수다',
      description: '동기들과 웃고 떠들며 지친 마음을 환기합니다. (열정 +6)',
      type: WeeklyActivityType.social,
      durationDays: 2,
      primaryStat: StatType.wisdom,
      successChance: 0.85,
      passionDelta: 6,
      socialDeltaOnSuccess: 1,
    ),
    WeeklyActivityOption(
      id: 'campus_club',
      title: '동아리 활동',
      description: '관심 동아리에 모여 작은 합동 과제와 교류를 즐깁니다. (열정 +2)',
      type: WeeklyActivityType.social,
      durationDays: 2,
      primaryStat: StatType.dexterity,
      secondaryStat: StatType.intelligence,
      successChance: 0.72,
      passionDelta: 2,
      socialDeltaOnSuccess: 1,
    ),
    WeeklyActivityOption(
      id: 'campus_walk',
      title: '교정 산책과 낮잠',
      description: '햇살이 드는 정원에서 잠시 쉬어가며 체력과 기운을 회복합니다. (열정 +8)',
      type: WeeklyActivityType.social,
      durationDays: 2,
      primaryStat: StatType.vitality,
      successChance: 0.90,
      passionDelta: 8,
    ),
    WeeklyActivityOption(
      id: 'campus_part_time',
      title: '서고 · 공방 아르바이트',
      description: '열정을 소모해 용돈과 실무 감각을 챙깁니다. (열정 -6 · 골드 보상)',
      type: WeeklyActivityType.social,
      durationDays: 3,
      primaryStat: StatType.dexterity,
      successChance: 0.75,
      passionDelta: -6,
      goldRewardOnSuccess: 26,
    ),
    WeeklyActivityOption(
      id: 'campus_sparring',
      title: '동기들과 친선 대련',
      description: '가볍게 검과 마법을 겨루며 실전 감각과 친목을 다집니다. (열정 -5)',
      type: WeeklyActivityType.social,
      durationDays: 2,
      primaryStat: StatType.strength,
      secondaryStat: StatType.dexterity,
      successChance: 0.68,
      passionDelta: -5,
      socialDeltaOnSuccess: 1,
    ),
    WeeklyActivityOption(
      id: 'campus_tea_gossip',
      title: '기숙사 티타임 · 소문 청취',
      description: '선배들과 차를 마시며 학교 안팎의 소문을 듣습니다. (열정 +5)',
      type: WeeklyActivityType.social,
      durationDays: 2,
      primaryStat: StatType.wisdom,
      secondaryStat: StatType.intelligence,
      successChance: 0.80,
      passionDelta: 5,
      codexHintId: 'region_arcadia',
      codexHintCategory: 'region',
    ),
  ];

  static const WeeklyActivityOption campusDormRest = WeeklyActivityOption(
    id: 'campus_dorm_rest',
    title: '기숙사 푹 쉬기',
    description: '수업과 걱정을 내려놓고 푹 자며 열정을 회복합니다. (열정 +14)',
    type: WeeklyActivityType.rest,
    durationDays: 3,
    passionDelta: GameConfig.passionRestRecovery,
  );

  static const List<MicroEvent> _ruinMicroEvents = [
    MicroEvent(
      id: 'micro_ruin_item',
      title: '수상한 유물 발견',
      prompt: '무너진 유적 틈에서 붉게 빛나는 펜던트를 발견했다. 어떻게 할까?',
      choices: [
        MicroEventChoice(
          id: 'take_item',
          label: '조용히 챙긴다',
          resultText: '펜던트를 팔아 22G를 얻었다.',
          goldDelta: 22,
          outcomes: [
            MicroEventOutcome(
              resultText: '진품 골동품이었다! 상점에 넘겨 28G를 손에 넣었다.',
              weight: 50,
              goldDelta: 28,
              passionDelta: 4,
            ),
            MicroEventOutcome(
              resultText: '불길한 저주가 깃든 모조품이었다! 치료비로 15G를 쓰고 기운이 빠졌다.',
              weight: 50,
              goldDelta: -15,
              passionDelta: -7,
              statDeltas: {StatType.wisdom: -0.3},
            ),
          ],
        ),
        MicroEventChoice(
          id: 'give_guard',
          label: '경비병에게 맡긴다',
          resultText: '성실한 태도를 인정받아 평판과 정신력이 올랐다.',
          socialDelta: 1,
          outcomes: [
            MicroEventOutcome(
              resultText: '위험물을 잘 신고했다며 경비대가 사례금 12G와 표창을 주었다!',
              weight: 55,
              goldDelta: 12,
              socialDelta: 1,
              passionDelta: 4,
              statDeltas: {StatType.wisdom: 0.4},
            ),
            MicroEventOutcome(
              resultText: '장황한 조서를 쓰느라 반나절을 날려 지쳐 버렸다.',
              weight: 45,
              passionDelta: -6,
            ),
          ],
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
          resultText: '보급 흔적을 찾았다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '오래된 탐사대 보급품에서 비상금 18G와 단서를 챙겼다!',
              weight: 52,
              goldDelta: 18,
              passionDelta: 4,
              statDeltas: {StatType.dexterity: 0.3},
            ),
            MicroEventOutcome(
              resultText: '막다른 함정 방이었다! 간신히 빠져나오다 발목을 삐었다.',
              weight: 48,
              passionDelta: -6,
              statDeltas: {StatType.vitality: -0.3},
            ),
          ],
        ),
        MicroEventChoice(
          id: 'right_wind',
          label: '오른쪽 바람 소리가 나는 길',
          resultText: '안전하게 출구를 찾았다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '시원한 바람이 출구로 이어졌다! 체력과 정신력이 맑아졌다.',
              weight: 55,
              passionDelta: 5,
              statDeltas: {StatType.vitality: 0.4, StatType.wisdom: 0.3},
            ),
            MicroEventOutcome(
              resultText: '차가운 습기에 갇혀 몇 시간을 헤맨 끝에야 겨우 빠져나왔다.',
              weight: 45,
              passionDelta: -7,
              statDeltas: {StatType.vitality: -0.2},
            ),
          ],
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
          resultText: '회복 물약을 발견했다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '먼지 사이에서 [생명 회복약]과 16G를 건졌다!',
              weight: 48,
              goldDelta: 16,
              passionDelta: 5,
              itemAdd: 'healing_potion',
            ),
            MicroEventOutcome(
              resultText: '녹슨 독침 함정이 튀어나왔다! 간신히 막았지만 몸이 욱신거린다.',
              weight: 52,
              passionDelta: -7,
              statDeltas: {StatType.vitality: -0.4},
            ),
          ],
        ),
        MicroEventChoice(
          id: 'skip_chest',
          label: '함정일 수 있으니 수련에 집중한다',
          resultText: '수련에 집중했다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '흔들림 없는 집중력으로 기초가 한층 단단해졌다!',
              weight: 60,
              passionDelta: 3,
              statDeltas: {StatType.vitality: 0.4, StatType.wisdom: 0.3},
            ),
            MicroEventOutcome(
              resultText: '뒤늦게 다른 모험가가 그 상자에서 보물을 꺼내는 걸 보고 속이 쓰렸다.',
              weight: 40,
              passionDelta: -5,
            ),
          ],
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
          resultText: '자세를 교정했다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '오랜 버릇을 고쳐 몸이 놀랍도록 가벼워졌다!',
              weight: 58,
              passionDelta: 5,
              statDeltas: {StatType.dexterity: 0.4, StatType.strength: 0.4},
            ),
            MicroEventOutcome(
              resultText: '체형에 안 맞는 엉터리 훈수여서 오히려 리듬이 무너졌다.',
              weight: 42,
              passionDelta: -5,
              statDeltas: {StatType.dexterity: -0.2},
            ),
          ],
        ),
        MicroEventChoice(
          id: 'keep_own',
          label: '내 방식대로 밀어붙인다',
          resultText: '내 방식으로 수련했다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '고집스럽게 반복한 끝에 나만의 감각을 깨우쳤다!',
              weight: 50,
              passionDelta: 4,
              statDeltas: {StatType.strength: 0.5},
            ),
            MicroEventOutcome(
              resultText: '무리한 자세를 반복하다 어깨에 담이 걸렸다.',
              weight: 50,
              passionDelta: -6,
              statDeltas: {StatType.vitality: -0.3},
            ),
          ],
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
          resultText: '대답을 마쳤다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '명쾌한 답변에 교수님이 크게 칭찬하며 가산점을 주었다! (열정 +6)',
              weight: 52,
              statDeltas: {StatType.intelligence: 0.5, StatType.wisdom: 0.3},
              passionDelta: 6,
              socialDelta: 1,
            ),
            MicroEventOutcome(
              resultText: '엉뚱한 답을 외쳐 강의실에 웃음이 터졌고 창피함에 기운이 꺾였다. (열정 -7)',
              weight: 48,
              passionDelta: -7,
              socialDelta: -1,
            ),
          ],
        ),
        MicroEventChoice(
          id: 'ask_peer',
          label: '옆자리 동기에게 슬쩍 눈빛을 보낸다',
          resultText: '동기에게 도움을 청했다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '동기가 기가 막히게 정답을 속삭여 주어 위기를 넘겼다! (열정 +3)',
              weight: 50,
              statDeltas: {StatType.dexterity: 0.3},
              passionDelta: 3,
            ),
            MicroEventOutcome(
              resultText: '컨닝하려다 교수님께 딱 들켜 호되게 혼났다! (열정 -8)',
              weight: 50,
              passionDelta: -8,
              socialDelta: -1,
            ),
          ],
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
          resultText: '덮개를 닫았다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '침착한 대처로 폭발을 막아 교수님께 큰 칭찬을 받았다! (열정 +6)',
              weight: 50,
              statDeltas: {StatType.dexterity: 0.5},
              passionDelta: 6,
              socialDelta: 1,
            ),
            MicroEventOutcome(
              resultText: '손등을 데어 버렸다! 왜 즉시 알리지 않았냐며 교수님께 크게 혼났다. (열정 -8)',
              weight: 50,
              statDeltas: {StatType.vitality: -0.3},
              passionDelta: -8,
              socialDelta: -1,
            ),
          ],
        ),
        MicroEventChoice(
          id: 'step_back',
          label: '일단 물러나 도움을 요청한다',
          resultText: '교수님께 알렸다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '안전을 최우선으로 판단했다며 교수님께 칭찬을 받았다! (열정 +4)',
              weight: 52,
              statDeltas: {StatType.wisdom: 0.4},
              passionDelta: 4,
              socialDelta: 1,
            ),
            MicroEventOutcome(
              resultText: '큰 사고는 없었지만 뒤처리를 도맡느라 진이 쭉 빠졌다. (열정 -6)',
              weight: 48,
              statDeltas: {StatType.vitality: -0.2},
              passionDelta: -6,
            ),
          ],
        ),
      ],
    ),
    MicroEvent(
      id: 'micro_course_drowsy',
      title: '오후 수업의 지독한 졸음',
      prompt: '따뜻한 햇살과 교수님의 낮은 목소리가 눈꺼풀을 짓누른다.',
      choices: [
        MicroEventChoice(
          id: 'pinch_stay',
          label: '찬물로 세수하고 끝까지 집중한다',
          resultText: '잠을 쫓았다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '정신이 번쩍 들어 시험에 나올 핵심 필기를 완벽히 받아 적었다!',
              weight: 55,
              statDeltas: {StatType.wisdom: 0.5, StatType.intelligence: 0.4},
              passionDelta: -4,
            ),
            MicroEventOutcome(
              resultText: '눈만 뜬 채 멍하니 흘려보내 피로만 배로 쌓였다.',
              weight: 45,
              passionDelta: -7,
            ),
          ],
        ),
        MicroEventChoice(
          id: 'short_nap',
          label: '앞사람 뒤에 숨어 잠시 눈을 붙인다',
          resultText: '잠깐 눈을 감았다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '기적 같은 꿀잠으로 머리가 말끔히 개운해졌다! (열정 +8)',
              weight: 50,
              passionDelta: 8,
            ),
            MicroEventOutcome(
              resultText: '코를 골다 교수님께 걸려 교실 뒤에 서서 들었다... (열정 -7)',
              weight: 50,
              passionDelta: -7,
              socialDelta: -1,
            ),
          ],
        ),
      ],
    ),
  ];

  static const List<MicroEvent> _socialMicroEvents = [
    MicroEvent(
      id: 'micro_social_snack',
      title: '동기의 깜짝 간식',
      prompt: '친구가 왕도 빵집에서 사 온 따뜻한 파이를 건넸다.',
      choices: [
        MicroEventChoice(
          id: 'share_joy',
          label: '고맙게 받아 함께 나눠 먹는다',
          resultText: '파이를 나눠 먹었다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '달콤한 향과 웃음으로 피로가 싹 사라졌다! (열정 +8)',
              weight: 68,
              passionDelta: 8,
              socialDelta: 1,
            ),
            MicroEventOutcome(
              resultText: '보관이 잘못된 파이여서 배탈이 나 하루 종일 고생했다! (열정 -6)',
              weight: 32,
              passionDelta: -6,
              statDeltas: {StatType.vitality: -0.2},
            ),
          ],
        ),
        MicroEventChoice(
          id: 'decline_diet',
          label: '정중히 사양하고 공부 노트를 본다',
          resultText: '정중히 사양했다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '아쉬움을 뒤로하고 알차게 복습을 마쳤다!',
              weight: 55,
              statDeltas: {StatType.intelligence: 0.4},
              passionDelta: -2,
            ),
            MicroEventOutcome(
              resultText: '친구가 머쓱해져 분위기가 어색해졌고 괜히 신경이 쓰였다.',
              weight: 45,
              passionDelta: -5,
            ),
          ],
        ),
      ],
    ),
    MicroEvent(
      id: 'micro_social_rumor',
      title: '복도의 날 선 소문',
      prompt: '어느 귀족 생도가 당신의 실력을 은근히 비웃는 말을 들었다.',
      choices: [
        MicroEventChoice(
          id: 'laugh_off',
          label: '가볍게 웃어넘기고 갈 길을 간다',
          resultText: '웃어넘겼다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '여유로운 태도가 오히려 멋져 보여 주변의 호평을 받았다! (열정 +5)',
              weight: 55,
              statDeltas: {StatType.wisdom: 0.4},
              passionDelta: 5,
              socialDelta: 1,
            ),
            MicroEventOutcome(
              resultText: '속으로 꾹 참았지만 괜히 기분이 상해 온종일 찝찝했다.',
              weight: 45,
              passionDelta: -6,
            ),
          ],
        ),
        MicroEventChoice(
          id: 'brood_angry',
          label: '마음에 담아 두고 실력으로 보여주겠다고 다짐한다',
          resultText: '이를 악물었다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '분노를 투지로 바꿔 실력을 바짝 끌어올렸다!',
              weight: 45,
              statDeltas: {StatType.strength: 0.4, StatType.intelligence: 0.3},
              passionDelta: 3,
            ),
            MicroEventOutcome(
              resultText: '억울함에 하루 종일 집중이 안 되고 기운만 뚝 떨어졌다...',
              weight: 55,
              passionDelta: -8,
            ),
          ],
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
          resultText: '경비대에 신고했다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '주인의 사례금 14G와 정직한 평판을 함께 얻었다!',
              weight: 60,
              goldDelta: 14,
              socialDelta: 1,
              passionDelta: 4,
            ),
            MicroEventOutcome(
              resultText: '도리어 소매치기로 의심받아 한참을 해명하느라 지쳤다.',
              weight: 40,
              passionDelta: -6,
            ),
          ],
        ),
        MicroEventChoice(
          id: 'keep_pouch',
          label: '주위를 살피고 챙긴다',
          resultText: '주머니를 챙겼다.',
          outcomes: [
            MicroEventOutcome(
              resultText: '진짜 은화 22G가 들어 있었다! 찜찜하지만 지갑은 두둑해졌다.',
              weight: 48,
              goldDelta: 22,
              statDeltas: {StatType.wisdom: -0.2},
            ),
            MicroEventOutcome(
              resultText: '장난삼아 둔 돌멩이 주머니였다! 지나가던 상인에게 비웃음만 샀다.',
              weight: 52,
              passionDelta: -6,
              socialDelta: -1,
            ),
          ],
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

  /// 돌발 이벤트 선택지의 여러 결과 중 하나를 가중치 기반으로 무작위 결정한다.
  MicroEventChoice resolveMicroChoice(MicroEventChoice choice) {
    if (choice.outcomes.isEmpty) return choice;
    final totalWeight = choice.outcomes.fold<int>(
      0,
      (sum, o) => sum + o.weight,
    );
    var roll = _random.nextInt(totalWeight);
    MicroEventOutcome picked = choice.outcomes.last;
    for (final outcome in choice.outcomes) {
      roll -= outcome.weight;
      if (roll < 0) {
        picked = outcome;
        break;
      }
    }
    return MicroEventChoice(
      id: choice.id,
      label: choice.label,
      resultText: picked.resultText,
      statDeltas: picked.statDeltas,
      goldDelta: picked.goldDelta,
      passionDelta: picked.passionDelta,
      itemAdd: picked.itemAdd,
      socialDelta: picked.socialDelta,
    );
  }

  /// 열정치를 반영한 실제 성공 확률 계산.
  double effectiveSuccessChance(double baseChance, int passion) {
    return (baseChance + AcademyService.passionSuccessModifier(passion))
        .clamp(0.10, 0.95);
  }

  /// 매주 조금씩 달라지는 아카데미 사교·교내 일상 선택지 3종 + 기숙사 휴식.
  List<WeeklyActivityOption> buildCampusOptions(Character character) {
    final seed = character.age * 100 + character.month * 13 + character.day;
    final rng = RandomProvider(seed);
    final shuffled = List<WeeklyActivityOption>.from(_campusPool);
    for (var i = shuffled.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = shuffled[i];
      shuffled[i] = shuffled[j];
      shuffled[j] = tmp;
    }
    return [...shuffled.take(3), campusDormRest];
  }

  /// 번아웃(열정 20 이하) 시 한 달(30일)을 통째로 날리고, 그 사이 걸친 시험을 결시 처리한다.
  ({
    Character character,
    bool crossedYearBoundary,
    bool enteredMarchNewYear,
    List<String> failedExamTitles,
  }) applyBurnoutPenalty(Character character) {
    var age = character.age;
    var month = character.month;
    var day = character.day;
    var crossedYear = false;
    var enteredMarch = false;
    final examScores = Map<String, int>.from(character.examScores);
    final burnedExams = Set<String>.from(character.burnedOutExamKeys);
    final failedExamTitles = <String>[];
    final visitedMonths = <(int, int)>{(age, month)};

    for (var i = 0; i < GameConfig.burnoutSkipDays; i++) {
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
        visitedMonths.add((age, month));
      }
    }

    if (character.academyPhase == AcademyPhase.enrolled) {
      for (final (y, m) in visitedMonths) {
        final exam = switch (m) {
          4 => (key: '${y}_spring_mid', title: '1학기 중간고사'),
          6 => (key: '${y}_spring_final', title: '1학기 기말고사'),
          10 => (key: '${y}_fall_mid', title: '2학기 중간고사'),
          12 => (key: '${y}_fall_final', title: '2학기 기말고사'),
          _ => null,
        };
        if (exam != null && !examScores.containsKey(exam.key)) {
          final failScore = 18 + _random.nextInt(12);
          examScores[exam.key] = failScore;
          burnedExams.add(exam.key);
          failedExamTitles.add('${exam.title}($failScore점)');
        }
      }
    }

    return (
      character: character.copyWith(
        age: age,
        month: month,
        day: day,
        passion: GameConfig.burnoutRecoveredPassion,
        examScores: examScores,
        burnedOutExamKeys: burnedExams,
      ),
      crossedYearBoundary: crossedYear,
      enteredMarchNewYear: enteredMarch,
      failedExamTitles: failedExamTitles,
    );
  }

  /// 선택한 활동들을 7일(하루씩) 타임라인 시뮬레이션으로 펼쳐 생성한다.
  WeeklySimulationPlan simulateWeek({
    required Character character,
    required List<WeeklyActivityOption> chosenActivities,
  }) {
    final steps = <WeeklyDayStep>[];
    final linkedEventIds = <String>[];
    final linkedAcademyStories = <({String trackId, int stageIndex})>[];
    var age = character.age;
    var month = character.month;
    var day = character.day;
    var crossedYear = false;
    var enteredMarch = false;
    var totalPassionDelta = 0;

    // 7일 일정 슬롯에 활동 배정
    final daySlots = <WeeklyActivityOption?>[];
    for (final act in chosenActivities) {
      if (act.linkedEventId != null && !linkedEventIds.contains(act.linkedEventId)) {
        linkedEventIds.add(act.linkedEventId!);
      }
      if (act.linkedStoryTrackId != null && act.linkedStoryStageIndex != null) {
        linkedAcademyStories.add((
          trackId: act.linkedStoryTrackId!,
          stageIndex: act.linkedStoryStageIndex!,
        ));
      }
      for (var d = 0; d < act.durationDays && daySlots.length < GameConfig.daysPerWeek; d++) {
        daySlots.add(act);
      }
    }
    while (daySlots.length < GameConfig.daysPerWeek) {
      daySlots.add(null);
    }

    // 아무 일정도 고르지 않고 한 주를 쉰 경우 열정 크게 회복
    if (chosenActivities.isEmpty) {
      totalPassionDelta += GameConfig.passionRestRecovery;
    }

    var microEventCount = 0;
    for (var i = 0; i < GameConfig.daysPerWeek; i++) {
      final act = daySlots[i];
      final isFirstDayOfAct = act != null && (i == 0 || daySlots[i - 1]?.id != act.id);
      final isLastDayOfAct =
          act != null &&
          (i == GameConfig.daysPerWeek - 1 || daySlots[i + 1]?.id != act.id);

      MicroEvent? micro;
      if (act != null &&
          microEventCount < 1 &&
          !isFirstDayOfAct &&
          _random.nextDouble() < 0.45) {
        micro = _pickMicroEvent(act.type);
        microEventCount++;
      } else if (act != null &&
          act.durationDays >= GameConfig.daysPerWeek &&
          i == 3 &&
          microEventCount < 1) {
        micro = _pickMicroEvent(act.type);
        microEventCount++;
      }

      if (act == null) {
        final restGain = (chosenActivities.isEmpty && i == GameConfig.daysPerWeek - 1)
            ? GameConfig.passionRestRecovery
            : 0;
        steps.add(
          WeeklyDayStep(
            month: month,
            day: day,
            activityTitle: '휴식',
            passionDelta: restGain,
            message: chosenActivities.isEmpty && i == GameConfig.daysPerWeek - 1
                ? '$month월 $day일 — ${character.name}은(는) 푹 쉬며 열정을 회복했다! (열정 +$restGain)'
                : '$month월 $day일 — ${character.name}은(는) 숨을 고르며 컨디션을 정비했다.',
          ),
        );
      } else if (isLastDayOfAct &&
          (act.type == WeeklyActivityType.growth ||
              act.type == WeeklyActivityType.course ||
              act.type == WeeklyActivityType.social ||
              act.type == WeeklyActivityType.rest ||
              act.type == WeeklyActivityType.breakFocus)) {
        final chance = effectiveSuccessChance(
          act.successChance,
          character.passion,
        );
        final success = act.type == WeeklyActivityType.rest
            ? true
            : _random.nextDouble() < chance;
        final deltas = <StatType, double>{};
        if (act.primaryStat != null) {
          deltas[act.primaryStat!] = switch (act.type) {
            WeeklyActivityType.growth => success ? 1.5 : 0.3,
            WeeklyActivityType.course => success ? 1.0 : 0.25,
            WeeklyActivityType.social => success ? 0.5 : 0.15,
            WeeklyActivityType.breakFocus => success ? 1.6 : 0.4,
            _ => 0.0,
          };
        }
        if (act.secondaryStat != null) {
          deltas[act.secondaryStat!] = switch (act.type) {
            WeeklyActivityType.social => success ? 0.25 : 0.0,
            _ => success ? 0.5 : 0.1,
          };
        }
        final goldGain = success ? act.goldRewardOnSuccess : 0;
        final socialGain = success ? act.socialDeltaOnSuccess : 0;
        final pDelta = act.passionDelta;
        totalPassionDelta += pDelta;
        final pText = pDelta == 0
            ? ''
            : ' · 열정 ${pDelta > 0 ? '+' : ''}$pDelta';
        final resultWord = act.type == WeeklyActivityType.rest
            ? '충분한 휴식'
            : (success ? '성공' : '아쉬운 실패');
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
            passionDelta: pDelta,
            socialDelta: socialGain,
            codexHintId: success ? act.codexHintId : null,
            codexHintCategory: success ? act.codexHintCategory : null,
            message:
                '$month월 $day일 — ${character.name}은(는) [${act.title}]을(를) 마쳤다! ($resultWord$pText)',
          ),
        );
      } else {
        if (isLastDayOfAct) {
          final pDelta = act.passionDelta;
          totalPassionDelta += pDelta;
          steps.add(
            WeeklyDayStep(
              month: month,
              day: day,
              activityTitle: act.title,
              activityType: act.type,
              microEvent: micro,
              passionDelta: pDelta,
              message:
                  '$month월 $day일 — ${_dayFlavor(act, character.name)}'
                  '${pDelta == 0 ? '' : ' (열정 ${pDelta > 0 ? '+' : ''}$pDelta)'}',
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
      totalPassionDelta: totalPassionDelta,
      linkedEventIds: linkedEventIds,
      linkedAcademyStories: linkedAcademyStories,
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
          passionDelta: -GameConfig.passionCostPerCourse,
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
      WeeklyActivityType.academyStory => _courseMicroEvents,
      WeeklyActivityType.social || WeeklyActivityType.rest =>
        _socialMicroEvents,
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
      WeeklyActivityType.academyStory =>
        '$name은(는) [${act.title}]의 단서를 좇아 바쁘게 움직였다.',
      WeeklyActivityType.social =>
        '$name은(는) [${act.title}]으로 학교에서 즐거운 시간을 보내고 있다.',
      WeeklyActivityType.rest =>
        '$name은(는) 기숙사에서 느긋하게 휴식을 취하고 있다.',
      WeeklyActivityType.breakFocus =>
        '$name은(는) 방학 동안 [${act.title}]에 몰두하고 있다.',
      WeeklyActivityType.daily =>
        '$name은(는) [${act.title}] 일을 차분히 처리하고 있다.',
    };
  }
}
