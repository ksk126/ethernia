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
    this.relationshipTarget,
    this.relationshipDeltaOnSuccess = 0,
    this.flagSetOnSuccess,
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
  final String? relationshipTarget;
  final int relationshipDeltaOnSuccess;
  final String? flagSetOnSuccess;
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
    this.relationshipDeltas = const {},
    this.flagsToSet = const [],
    this.codexId,
    this.codexCategory,
  });

  final String resultText;
  final int weight;
  final Map<StatType, double> statDeltas;
  final int goldDelta;
  final int passionDelta;
  final String? itemAdd;
  final int socialDelta;
  final Map<String, int> relationshipDeltas;
  final List<String> flagsToSet;
  final String? codexId;
  final String? codexCategory;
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
    this.relationshipDeltas = const {},
    this.flagsToSet = const [],
    this.codexId,
    this.codexCategory,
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
  final Map<String, int> relationshipDeltas;
  final List<String> flagsToSet;
  final String? codexId;
  final String? codexCategory;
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
    this.relationshipDeltas = const {},
    this.flagsToSet = const [],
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
  final Map<String, int> relationshipDeltas;
  final List<String> flagsToSet;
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
      id: 'campus_visit_leonhardt',
      title: '레온하르트 교수 찾아가 질문하기',
      description: '역사학 연구실을 찾아가 수업 중 궁금했던 점을 여쭙습니다. (지혜·지능 · 레온하르트 호감도 +2)',
      type: WeeklyActivityType.social,
      durationDays: 2,
      primaryStat: StatType.wisdom,
      secondaryStat: StatType.intelligence,
      successChance: 0.78,
      passionDelta: -3,
      relationshipTarget: 'npc_leonhardt',
      relationshipDeltaOnSuccess: 2,
      codexHintId: 'npc_leonhardt',
      codexHintCategory: 'character',
    ),
    WeeklyActivityOption(
      id: 'campus_errand_solver',
      title: '교내 분실물 · 민원 해결 돕기',
      description: '게시판에 붙은 작은 부탁을 해결하며 평판과 실마리를 쌓습니다. (해결사 스토리 해금 단서)',
      type: WeeklyActivityType.social,
      durationDays: 2,
      primaryStat: StatType.dexterity,
      secondaryStat: StatType.wisdom,
      successChance: 0.74,
      passionDelta: -4,
      socialDeltaOnSuccess: 1,
      goldRewardOnSuccess: 14,
      flagSetOnSuccess: 'academy_problem_solved',
    ),
    WeeklyActivityOption(
      id: 'campus_noble_salon',
      title: '귀족 생도 사교 살롱 참여',
      description: '예법과 화술을 닦으며 카일 및 귀족 가문과 안면을 틉니다. (지위 상승 · 카일 호감도 +2)',
      type: WeeklyActivityType.social,
      durationDays: 2,
      primaryStat: StatType.wisdom,
      successChance: 0.72,
      passionDelta: -3,
      socialDeltaOnSuccess: 1,
      relationshipTarget: 'npc_kyle',
      relationshipDeltaOnSuccess: 2,
      codexHintId: 'npc_kyle',
      codexHintCategory: 'character',
    ),
    WeeklyActivityOption(
      id: 'campus_visit_laila',
      title: '라일라 교수와 교정 답사',
      description: '교정 외곽 지형을 살피며 야외 탐험 감각과 호감도를 높입니다. (민첩·체력 · 라일라 호감도 +2)',
      type: WeeklyActivityType.social,
      durationDays: 2,
      primaryStat: StatType.dexterity,
      secondaryStat: StatType.vitality,
      successChance: 0.76,
      passionDelta: -4,
      relationshipTarget: 'npc_laila',
      relationshipDeltaOnSuccess: 2,
      codexHintId: 'npc_laila',
      codexHintCategory: 'character',
    ),
    WeeklyActivityOption(
      id: 'campus_study_with_elena',
      title: '엘레나와 방과 후 합동 훈련',
      description: '동기와 함께 부족한 기초를 보완하며 깊은 우정을 다집니다. (엘레나 호감도 +2)',
      type: WeeklyActivityType.social,
      durationDays: 2,
      primaryStat: StatType.strength,
      secondaryStat: StatType.wisdom,
      successChance: 0.78,
      passionDelta: -3,
      relationshipTarget: 'npc_elena',
      relationshipDeltaOnSuccess: 2,
      codexHintId: 'npc_elena',
      codexHintCategory: 'character',
    ),
    WeeklyActivityOption(
      id: 'campus_library_research',
      title: '대도서관 개인 열람',
      description: '조용한 서고에서 문헌을 파고들며 지능과 지혜를 쌓습니다. (사서 호감도 +1)',
      type: WeeklyActivityType.social,
      durationDays: 2,
      primaryStat: StatType.intelligence,
      secondaryStat: StatType.wisdom,
      successChance: 0.76,
      passionDelta: -4,
      relationshipTarget: 'npc_librarian',
      relationshipDeltaOnSuccess: 1,
      codexHintId: 'npc_librarian',
      codexHintCategory: 'character',
    ),
    WeeklyActivityOption(
      id: 'campus_cafe',
      title: '학생 휴게실 수다',
      description: '미리아와 동기들과 웃고 떠들며 지친 마음을 환기합니다. (열정 +6 · 미리아 호감도 +2)',
      type: WeeklyActivityType.social,
      durationDays: 2,
      primaryStat: StatType.wisdom,
      successChance: 0.85,
      passionDelta: 6,
      socialDeltaOnSuccess: 1,
      relationshipTarget: 'npc_miria',
      relationshipDeltaOnSuccess: 2,
      codexHintId: 'npc_miria',
      codexHintCategory: 'character',
    ),
    WeeklyActivityOption(
      id: 'campus_club',
      title: '동아리 활동',
      description: '관심 동아리에 모여 작은 합동 과제와 교류를 즐깁니다. (열정 +2 · 에이든 호감도 +2)',
      type: WeeklyActivityType.social,
      durationDays: 2,
      primaryStat: StatType.dexterity,
      secondaryStat: StatType.intelligence,
      successChance: 0.72,
      passionDelta: 2,
      socialDeltaOnSuccess: 1,
      relationshipTarget: 'npc_aiden',
      relationshipDeltaOnSuccess: 2,
      codexHintId: 'npc_aiden',
      codexHintCategory: 'character',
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
      goldRewardOnSuccess: 28,
    ),
    WeeklyActivityOption(
      id: 'campus_sparring',
      title: '동기들과 친선 대련',
      description: '가볍게 검과 마법을 겨루며 실전 감각과 라이벌과의 인연을 다집니다. (열정 -5)',
      type: WeeklyActivityType.social,
      durationDays: 2,
      primaryStat: StatType.strength,
      secondaryStat: StatType.dexterity,
      successChance: 0.68,
      passionDelta: -5,
      socialDeltaOnSuccess: 1,
      relationshipTarget: 'npc_rival',
      relationshipDeltaOnSuccess: 2,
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
    WeeklyActivityOption(
      id: 'campus_chapel_volunteer',
      title: '예배당 조용한 봉사',
      description: '이사벨 교수를 도와 부상 생도와 예배당을 돌봅니다. (정신력·체력 · 이사벨 호감도 +1)',
      type: WeeklyActivityType.social,
      durationDays: 2,
      primaryStat: StatType.wisdom,
      secondaryStat: StatType.vitality,
      successChance: 0.82,
      passionDelta: 3,
      socialDeltaOnSuccess: 1,
      relationshipTarget: 'npc_isabel',
      relationshipDeltaOnSuccess: 1,
    ),
    WeeklyActivityOption(
      id: 'campus_workshop_tinker',
      title: '공방 자투리 부품 제작',
      description: '드워넬 교수 곁에서 작은 태엽 부품을 손질하며 용돈을 얻습니다. (드워넬 호감도 +1)',
      type: WeeklyActivityType.social,
      durationDays: 2,
      primaryStat: StatType.dexterity,
      secondaryStat: StatType.intelligence,
      successChance: 0.72,
      passionDelta: -4,
      goldRewardOnSuccess: 16,
      relationshipTarget: 'npc_dwornell',
      relationshipDeltaOnSuccess: 1,
    ),
  ];

  static WeeklyActivityOption _majorProfessorVisitFor(Character character) {
    return switch (character.classId) {
      'warrior' => const WeeklyActivityOption(
        id: 'campus_visit_garen',
        title: '가렌 교관 찾아가 자세 질문',
        description: '연무장 구석에서 가렌 교관에게 실전 검격의 비결을 여쭙습니다. (힘·체력 · 가렌 호감도 +2)',
        type: WeeklyActivityType.social,
        durationDays: 2,
        primaryStat: StatType.strength,
        secondaryStat: StatType.vitality,
        successChance: 0.76,
        passionDelta: -4,
        relationshipTarget: 'npc_garen',
        relationshipDeltaOnSuccess: 2,
        codexHintId: 'npc_garen',
        codexHintCategory: 'character',
      ),
      'mage' => const WeeklyActivityOption(
        id: 'campus_visit_seria',
        title: '세리아 교수 찾아가 술식 질문',
        description: '마법 연구실을 방문해 마력 제어의 미묘한 원리를 여쭙습니다. (지능·민첩 · 세리아 호감도 +2)',
        type: WeeklyActivityType.social,
        durationDays: 2,
        primaryStat: StatType.intelligence,
        secondaryStat: StatType.dexterity,
        successChance: 0.76,
        passionDelta: -4,
        relationshipTarget: 'npc_seria',
        relationshipDeltaOnSuccess: 2,
        codexHintId: 'npc_seria',
        codexHintCategory: 'character',
      ),
      'engineer' => const WeeklyActivityOption(
        id: 'campus_visit_dwornell',
        title: '드워넬 교수 찾아가 회로 질문',
        description: '연금술 공방에서 괴짜 교수님과 마도 회로 설계를 논의합니다. (민첩·지능 · 드워넬 호감도 +2)',
        type: WeeklyActivityType.social,
        durationDays: 2,
        primaryStat: StatType.dexterity,
        secondaryStat: StatType.intelligence,
        successChance: 0.76,
        passionDelta: -4,
        relationshipTarget: 'npc_dwornell',
        relationshipDeltaOnSuccess: 2,
        codexHintId: 'npc_dwornell',
        codexHintCategory: 'character',
      ),
      'cleric' => const WeeklyActivityOption(
        id: 'campus_visit_isabel',
        title: '이사벨 교수 찾아가 신학 질문',
        description: '예배당 뒤편 서재에서 고대 신앙과 치유 기도의 뜻을 여쭙습니다. (정신력·체력 · 이사벨 호감도 +2)',
        type: WeeklyActivityType.social,
        durationDays: 2,
        primaryStat: StatType.wisdom,
        secondaryStat: StatType.vitality,
        successChance: 0.78,
        passionDelta: -3,
        relationshipTarget: 'npc_isabel',
        relationshipDeltaOnSuccess: 2,
        codexHintId: 'npc_isabel',
        codexHintCategory: 'character',
      ),
      _ => _campusPool.first,
    };
  }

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
              flagsToSet: ['academy_problem_solved'],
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
              flagsToSet: ['academy_problem_solved'],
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

  /// 특정 전공 수업 수강 시 등장하는 관련 인물(교수·동기) 전용 짧은 돌발 이벤트 풀.
  static const Map<String, List<MicroEvent>> _courseMicroEventsByCourseId = {
    'course_sword': [
      MicroEvent(
        id: 'micro_sword_garen',
        title: '가렌 교관의 원포인트 지도',
        prompt: '실습 도중 가렌 교관이 다가와 당신의 목검 손잡이를 톡 쳤다.',
        choices: [
          MicroEventChoice(
            id: 'garen_follow',
            label: '교관의 시범을 끝까지 따라 해 본다',
            resultText: '자세를 교정했다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '깔끔한 베기 소리에 가렌 교관이 흐뭇하게 고개를 끄덕였다! (가렌 호감도 +2)',
                weight: 65,
                statDeltas: {StatType.strength: 0.5},
                passionDelta: 4,
                relationshipDeltas: {'npc_garen': 2},
                codexId: 'npc_garen',
                codexCategory: 'character',
              ),
              MicroEventOutcome(
                resultText: '힘이 너무 들어가 자세가 무너졌다. 조금 따끔하게 지적받았다. (가렌 호감도 +1)',
                weight: 35,
                passionDelta: -4,
                relationshipDeltas: {'npc_garen': 1},
                codexId: 'npc_garen',
                codexCategory: 'character',
              ),
            ],
          ),
          MicroEventChoice(
            id: 'garen_ask_tip',
            label: '호흡법과 보폭에 대해 짧게 질문한다',
            resultText: '질문을 건넸다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '교관이 "질문이 좋군"이라며 실전 비결을 귀띔해 주었다! (가렌 호감도 +2)',
                weight: 65,
                statDeltas: {StatType.vitality: 0.4},
                relationshipDeltas: {'npc_garen': 2},
                codexId: 'npc_garen',
                codexCategory: 'character',
              ),
              MicroEventOutcome(
                resultText: '"말로 배우려 하지 말고 몸을 움직여라!"라며 추가 구보를 뛰었다.',
                weight: 35,
                statDeltas: {StatType.vitality: 0.3},
                passionDelta: -5,
                relationshipDeltas: {'npc_garen': -1},
              ),
            ],
          ),
        ],
      ),
      MicroEvent(
        id: 'micro_sword_elena',
        title: '엘레나와의 대련 짝 배정',
        prompt: '오늘 대련 상대로 귀족 생도 엘레나가 배정되었다.',
        choices: [
          MicroEventChoice(
            id: 'elena_sync',
            label: '먼저 인사하고 합을 맞춰 보자고 제안한다',
            resultText: '합을 맞췄다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '호흡이 잘 맞아 훈련이 금세 즐거워졌다! (엘레나 호감도 +2)',
                weight: 70,
                statDeltas: {StatType.dexterity: 0.4},
                passionDelta: 4,
                relationshipDeltas: {'npc_elena': 2},
                codexId: 'npc_elena',
                codexCategory: 'character',
              ),
              MicroEventOutcome(
                resultText: '실수로 목검이 스쳐 어색한 침묵이 흘렀다.',
                weight: 30,
                passionDelta: -3,
              ),
            ],
          ),
          MicroEventChoice(
            id: 'elena_rival',
            label: '진지하게 승부를 걸어 실력을 시험한다',
            resultText: '전력을 다했다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '팽팽한 승부 끝에 서로의 실력을 인정하게 되었다! (엘레나 호감도 +1)',
                weight: 55,
                statDeltas: {StatType.strength: 0.5},
                relationshipDeltas: {'npc_elena': 1},
                codexId: 'npc_elena',
                codexCategory: 'character',
              ),
              MicroEventOutcome(
                resultText: '너무 거칠게 밀어붙이다 교관에게 제지당했다. (엘레나 호감도 -1)',
                weight: 45,
                passionDelta: -4,
                relationshipDeltas: {'npc_elena': -1},
              ),
            ],
          ),
        ],
      ),
    ],
    'course_magic': [
      MicroEvent(
        id: 'micro_magic_seria',
        title: '세리아 교수의 즉석 마력 조율',
        prompt: '마법진을 그리던 중 세리아 교수가 가까이 다가와 파장을 살펴보았다.',
        choices: [
          MicroEventChoice(
            id: 'seria_focus',
            label: '지시에 맞춰 차분히 마력을 조율한다',
            resultText: '마력을 조율했다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '영롱한 빛이 피어오르며 세리아 교수가 감탄했다! (세리아 호감도 +2)',
                weight: 68,
                statDeltas: {StatType.intelligence: 0.5},
                passionDelta: 4,
                relationshipDeltas: {'npc_seria': 2},
                codexId: 'npc_seria',
                codexCategory: 'character',
              ),
              MicroEventOutcome(
                resultText: '긴장해 술식이 흔들렸다. 교수는 괜찮다며 다음엔 집중하라고 했다.',
                weight: 32,
                passionDelta: -4,
                codexId: 'npc_seria',
                codexCategory: 'character',
              ),
            ],
          ),
          MicroEventChoice(
            id: 'seria_ask',
            label: '술식의 공명 원리에 대해 깊이 질문한다',
            resultText: '원리를 질문했다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '교수가 눈을 반짝이며 추가 메모를 건네주었다! (세리아 호감도 +2)',
                weight: 65,
                statDeltas: {StatType.wisdom: 0.4, StatType.intelligence: 0.3},
                relationshipDeltas: {'npc_seria': 2},
                codexId: 'npc_seria',
                codexCategory: 'character',
              ),
              MicroEventOutcome(
                resultText: '질문이 너무 앞서 나갔다며 기초 교재를 다시 읽으라는 말을 들었다.',
                weight: 35,
                passionDelta: -3,
              ),
            ],
          ),
        ],
      ),
      MicroEvent(
        id: 'micro_magic_aiden',
        title: '에이든의 서투른 주문 보조',
        prompt: '옆자리 에이든의 불꽃 주문이 삐걱거리며 꺼질 듯 깜빡였다.',
        choices: [
          MicroEventChoice(
            id: 'aiden_help',
            label: '손끝으로 마력 흐름을 살짝 보태 준다',
            resultText: '주문을 거들었다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '주문 안정에 성공하자 에이든이 환하게 웃으며 고마워했다! (에이든 호감도 +2)',
                weight: 70,
                statDeltas: {StatType.wisdom: 0.3},
                passionDelta: 4,
                relationshipDeltas: {'npc_aiden': 2},
                codexId: 'npc_aiden',
                codexCategory: 'character',
              ),
              MicroEventOutcome(
                resultText: '마력이 충돌해 둘 다 앞머리가 살짝 그을렸다.',
                weight: 30,
                passionDelta: -4,
                relationshipDeltas: {'npc_aiden': 1},
              ),
            ],
          ),
          MicroEventChoice(
            id: 'aiden_solo',
            label: '내 마법진 완성에만 집중한다',
            resultText: '내 과제에 집중했다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '완벽한 술식을 완성해 높은 점수를 받았다.',
                weight: 60,
                statDeltas: {StatType.intelligence: 0.4},
              ),
              MicroEventOutcome(
                resultText: '옆자리 소동에 신경이 쓰여 결국 둘 다 집중을 놓쳤다.',
                weight: 40,
                passionDelta: -4,
              ),
            ],
          ),
        ],
      ),
    ],
    'course_history': [
      MicroEvent(
        id: 'micro_hist_leonhardt',
        title: '레온하르트 교수의 고서 심부름',
        prompt: '수업 후 레온하르트 교수가 묵직한 연대기 뭉치를 안고 당신을 불렀다.',
        choices: [
          MicroEventChoice(
            id: 'leon_chat',
            label: '연구실까지 함께 옮기며 수업 내용을 여쭙는다',
            resultText: '함께 옮겼다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '교수가 따뜻한 차와 함께 흥미로운 비사를 들려주었다! (레온하르트 호감도 +2)',
                weight: 72,
                statDeltas: {StatType.wisdom: 0.5},
                passionDelta: 4,
                relationshipDeltas: {'npc_leonhardt': 2},
                codexId: 'npc_leonhardt',
                codexCategory: 'character',
              ),
              MicroEventOutcome(
                resultText: '책 먼지에 재채기가 터져 허둥지둥 인사하고 나왔다. (레온하르트 호감도 +1)',
                weight: 28,
                passionDelta: -2,
                relationshipDeltas: {'npc_leonhardt': 1},
                codexId: 'npc_leonhardt',
                codexCategory: 'character',
              ),
            ],
          ),
          MicroEventChoice(
            id: 'leon_quick',
            label: '책상에 빠르게 내려놓고 서둘러 나간다',
            resultText: '서둘러 자리를 떴다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '쉬는 시간을 알차게 챙겨 체력을 아꼈다.',
                weight: 60,
                passionDelta: 3,
              ),
              MicroEventOutcome(
                resultText: '급하게 놓다 연대기가 쏟아져 다시 정리하느라 진이 빠졌다.',
                weight: 40,
                passionDelta: -5,
                relationshipDeltas: {'npc_leonhardt': -1},
              ),
            ],
          ),
        ],
      ),
    ],
    'course_theology': [
      MicroEvent(
        id: 'micro_theo_isabel',
        title: '이사벨 교수의 짧은 문답',
        prompt: '명상이 끝난 뒤 이사벨 교수가 당신에게 고대 기도문에 관한 소감을 물었다.',
        choices: [
          MicroEventChoice(
            id: 'isabel_honest',
            label: '진솔한 생각을 차분히 말씀드린다',
            resultText: '소감을 나누었다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '교수가 잔잔한 미소로 깊은 통찰이라 칭찬했다! (이사벨 호감도 +2)',
                weight: 70,
                statDeltas: {StatType.wisdom: 0.5},
                passionDelta: 4,
                relationshipDeltas: {'npc_isabel': 2},
                codexId: 'npc_isabel',
                codexCategory: 'character',
              ),
              MicroEventOutcome(
                resultText: '조금 서툰 표현이었지만 성실한 태도를 인정받았다. (이사벨 호감도 +1)',
                weight: 30,
                relationshipDeltas: {'npc_isabel': 1},
                codexId: 'npc_isabel',
                codexCategory: 'character',
              ),
            ],
          ),
          MicroEventChoice(
            id: 'isabel_miria',
            label: '옆에서 약초를 다듬는 미리아를 조용히 돕는다',
            resultText: '미리아와 호흡을 맞췄다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '향긋한 약초 향 속에 금세 친해졌다! (미리아 호감도 +2)',
                weight: 70,
                passionDelta: 5,
                relationshipDeltas: {'npc_miria': 2},
                codexId: 'npc_miria',
                codexCategory: 'character',
              ),
              MicroEventOutcome(
                resultText: '실수로 잡초를 섞어 미리아가 웃으며 다시 골라냈다.',
                weight: 30,
                passionDelta: -2,
                relationshipDeltas: {'npc_miria': 1},
              ),
            ],
          ),
        ],
      ),
    ],
    'course_alchemy': [
      MicroEvent(
        id: 'micro_alch_dwornell',
        title: '드워넬 교수의 괴짜 시약 부탁',
        prompt: '드워넬 교수가 반짝이는 병을 흔들며 "색깔 좀 지켜봐 줄 텐가?"라고 웃었다.',
        choices: [
          MicroEventChoice(
            id: 'dwor_watch',
            label: '주의 깊게 색 변화를 기록하며 돕는다',
            resultText: '관찰을 도왔다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '완벽한 타이밍에 불을 꺼 교수가 크게 환호했다! (드워넬 호감도 +2 · +12G)',
                weight: 60,
                goldDelta: 12,
                statDeltas: {StatType.dexterity: 0.4},
                relationshipDeltas: {'npc_dwornell': 2},
                codexId: 'npc_dwornell',
                codexCategory: 'character',
                flagsToSet: ['academy_problem_solved'],
              ),
              MicroEventOutcome(
                resultText: '병에서 분홍 거품이 뿜어져 나와 온몸이 끈적해졌다. 그래도 교수는 즐거워했다.',
                weight: 40,
                passionDelta: -5,
                relationshipDeltas: {'npc_dwornell': 1},
                codexId: 'npc_dwornell',
                codexCategory: 'character',
              ),
            ],
          ),
          MicroEventChoice(
            id: 'dwor_safety',
            label: '보호 안경부터 챙겨 안전을 확보한다',
            resultText: '안전을 챙겼다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '기본기가 탄탄하다며 교수가 빙그레 웃었다! (드워넬 호감도 +1)',
                weight: 65,
                statDeltas: {StatType.wisdom: 0.3},
                relationshipDeltas: {'npc_dwornell': 1},
                codexId: 'npc_dwornell',
                codexCategory: 'character',
              ),
              MicroEventOutcome(
                resultText: '안경 쓰는 사이 실험이 끝나 버려 머쓱해졌다.',
                weight: 35,
                passionDelta: -3,
              ),
            ],
          ),
        ],
      ),
    ],
    'course_exploration': [
      MicroEvent(
        id: 'micro_exp_laila',
        title: '라일라 교수의 나침반 즉석 시험',
        prompt: '숲길 실습 중 라일라 교수가 지도를 접으며 "지금 북쪽이 어느 쪽이지?"라고 물었다.',
        choices: [
          MicroEventChoice(
            id: 'laila_read',
            label: '이끼와 바람의 방향으로 당당히 짚는다',
            resultText: '방향을 짚었다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '정확한 판단에 라일라 교수가 엄지를 치켜세웠다! (라일라 호감도 +2)',
                weight: 65,
                statDeltas: {StatType.dexterity: 0.4, StatType.wisdom: 0.3},
                passionDelta: 4,
                relationshipDeltas: {'npc_laila': 2},
                codexId: 'npc_laila',
                codexCategory: 'character',
              ),
              MicroEventOutcome(
                resultText: '아쉽게 반대 방향을 짚었지만 웃으며 설명을 들었다. (라일라 호감도 +1)',
                weight: 35,
                passionDelta: -4,
                relationshipDeltas: {'npc_laila': 1},
                codexId: 'npc_laila',
                codexCategory: 'character',
              ),
            ],
          ),
          MicroEventChoice(
            id: 'laila_aiden',
            label: '옆에 선 에이든과 표식을 함께 확인한다',
            resultText: '협동했다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '둘의 호흡으로 정답을 맞히며 부쩍 친해졌다! (에이든 호감도 +2)',
                weight: 70,
                statDeltas: {StatType.vitality: 0.3},
                relationshipDeltas: {'npc_aiden': 2},
                codexId: 'npc_aiden',
                codexCategory: 'character',
              ),
              MicroEventOutcome(
                resultText: '서로 다른 곳을 가리키다 시간을 놓쳤다.',
                weight: 30,
                passionDelta: -4,
              ),
            ],
          ),
        ],
      ),
    ],
    'course_commerce': [
      MicroEvent(
        id: 'micro_com_kyle',
        title: '카일의 모의 협상 제안',
        prompt: '과제 쉬는 시간, 귀족 생도 카일이 웃으며 가상의 거래를 제안했다.',
        choices: [
          MicroEventChoice(
            id: 'kyle_bold',
            label: '대담한 조건을 걸어 흥정에 맞선다',
            resultText: '흥정에 나섰다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '카일이 배짱이 좋다며 크게 웃고 간식을 샀다! (카일 호감도 +2 · 지위 +1)',
                weight: 60,
                socialDelta: 1,
                passionDelta: 4,
                relationshipDeltas: {'npc_kyle': 2},
                codexId: 'npc_kyle',
                codexCategory: 'character',
              ),
              MicroEventOutcome(
                resultText: '허점을 들켜 완패했지만 좋은 경험이 되었다.',
                weight: 40,
                passionDelta: -4,
                relationshipDeltas: {'npc_kyle': 1},
                codexId: 'npc_kyle',
                codexCategory: 'character',
              ),
            ],
          ),
          MicroEventChoice(
            id: 'kyle_ledger',
            label: '장부를 꼼꼼히 계산해 안정안을 제시한다',
            resultText: '안정안을 냈다.',
            outcomes: [
              MicroEventOutcome(
                resultText: '빈틈없는 계산으로 상업 과목 보너스를 챙겼다! (+12G)',
                weight: 68,
                goldDelta: 12,
                statDeltas: {StatType.intelligence: 0.3},
                relationshipDeltas: {'npc_kyle': 1},
              ),
              MicroEventOutcome(
                resultText: '자리 수 하나를 놓쳐 다시 계산하느라 지쳤다.',
                weight: 32,
                passionDelta: -4,
              ),
            ],
          ),
        ],
      ),
    ],
  };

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
      relationshipDeltas: picked.relationshipDeltas,
      flagsToSet: picked.flagsToSet,
      codexId: picked.codexId,
      codexCategory: picked.codexCategory,
    );
  }

  /// 열정치를 반영한 실제 성공 확률 계산.
  double effectiveSuccessChance(double baseChance, int passion) {
    return (baseChance + AcademyService.passionSuccessModifier(passion))
        .clamp(0.10, 0.95);
  }

  /// 매주 조금씩 달라지는 아카데미 사교·교내 일상 선택지 3종 + 기숙사 휴식(총 4개).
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
    return [_majorProfessorVisitFor(character), ...shuffled.take(2), campusDormRest];
  }

  /// 아카데미 주간 화면용 확장 교내 활동(전공 교수 질문 + 교내 민원/사교/친구/휴식 등 총 6개).
  List<WeeklyActivityOption> buildAcademyCampusOptions(Character character) {
    final seed = character.age * 100 + character.month * 17 + character.day;
    final rng = RandomProvider(seed);
    final majorProf = _majorProfessorVisitFor(character);
    final fixedExtras = <WeeklyActivityOption>[majorProf];

    final pool = List<WeeklyActivityOption>.from(_campusPool)
      ..removeWhere((o) => o.id == majorProf.id);
    // 교수 총애 / 해결사 / 명문가 인연 해금 루트에 매주 접근할 수 있도록
    // 최소 1개의 핵심 성장·호감 활동(레온하르트/민원 해결/귀족 살롱)을 우선 포함한다.
    final starterIds = [
      'campus_visit_leonhardt',
      'campus_errand_solver',
      'campus_noble_salon',
    ];
    final keyPickId = starterIds[rng.nextInt(starterIds.length)];
    final keyIdx = pool.indexWhere((o) => o.id == keyPickId);
    if (keyIdx >= 0) {
      fixedExtras.add(pool.removeAt(keyIdx));
    }
    for (var i = pool.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = pool[i];
      pool[i] = pool[j];
      pool[j] = tmp;
    }
    return [...fixedExtras, ...pool.take(3), campusDormRest];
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
        micro = _pickMicroEventForActivity(act);
        microEventCount++;
      } else if (act != null &&
          act.durationDays >= GameConfig.daysPerWeek &&
          i == 3 &&
          microEventCount < 1) {
        micro = _pickMicroEventForActivity(act);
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
        final relDeltas = <String, int>{};
        if (act.relationshipTarget != null) {
          final relGain = success
              ? act.relationshipDeltaOnSuccess
              : (act.relationshipDeltaOnSuccess > 0 ? 0 : act.relationshipDeltaOnSuccess);
          if (relGain != 0) {
            relDeltas[act.relationshipTarget!] = relGain;
          }
        }
        final flagsToSet = <String>[];
        if (success && act.flagSetOnSuccess != null) {
          flagsToSet.add(act.flagSetOnSuccess!);
        }
        if (!success &&
            character.academyPhase == AcademyPhase.enrolled &&
            (act.type == WeeklyActivityType.course ||
                act.type == WeeklyActivityType.growth ||
                act.type == WeeklyActivityType.breakFocus)) {
          flagsToSet.add('academy_experienced_failure');
        }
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
            relationshipDeltas: relDeltas,
            flagsToSet: flagsToSet,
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

  MicroEvent _pickMicroEventForActivity(WeeklyActivityOption act) {
    if (act.type == WeeklyActivityType.course) {
      final coursePool = _courseMicroEventsByCourseId[act.id];
      if (coursePool != null &&
          coursePool.isNotEmpty &&
          _random.nextDouble() < 0.55) {
        return _random.pickOne(coursePool);
      }
      return _random.pickOne(_courseMicroEvents);
    }
    return _pickMicroEvent(act.type);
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
