import '../models/character.dart';
import '../models/stats.dart';

/// 왕립 아카데미 정규 수업 정의.
class AcademyCourse {
  const AcademyCourse({
    required this.id,
    required this.title,
    required this.description,
    required this.primaryStat,
    this.secondaryStat,
    this.successChance = 0.62,
    this.codexHintId,
    this.codexHintCategory,
    this.goldRewardOnSuccess = 0,
  });

  final String id;
  final String title;
  final String description;
  final StatType primaryStat;
  final StatType? secondaryStat;
  final double successChance;
  final String? codexHintId;
  final String? codexHintCategory;
  final int goldRewardOnSuccess;
}

/// 방학 전용 집중 활동 정의.
class AcademyBreakActivity {
  const AcademyBreakActivity({
    required this.id,
    required this.title,
    required this.description,
    this.focusStat,
    this.isCodexExpedition = false,
    this.codexTargetId,
    this.codexTargetCategory,
    this.goldBonus = 0,
  });

  final String id;
  final String title;
  final String description;
  final StatType? focusStat;
  final bool isCodexExpedition;
  final String? codexTargetId;
  final String? codexTargetCategory;
  final int goldBonus;
}

/// 아카데미 계절/월별 행사 선택지.
class AcademyFestivalChoice {
  const AcademyFestivalChoice({
    required this.id,
    required this.label,
    required this.resultText,
    this.statDeltas = const {},
    this.goldDelta = 0,
    this.socialDelta = 0,
    this.relationshipTarget,
    this.relationshipDelta = 0,
    this.codexId,
    this.codexCategory,
  });

  final String id;
  final String label;
  final String resultText;
  final Map<StatType, double> statDeltas;
  final int goldDelta;
  final int socialDelta;
  final String? relationshipTarget;
  final int relationshipDelta;
  final String? codexId;
  final String? codexCategory;
}

/// 월별 아카데미 행사 이벤트 (예: 3월 봄 무도회).
class AcademyFestivalEvent {
  const AcademyFestivalEvent({
    required this.id,
    required this.month,
    required this.title,
    required this.description,
    required this.choices,
  });

  final String id;
  final int month;
  final String title;
  final String description;
  final List<AcademyFestivalChoice> choices;
}

/// 아카데미 학기·시간표·방학·계절 행사 데이터와 전환 문구를 관리하는 서비스.
class AcademyService {
  const AcademyService();

  static const List<AcademyCourse> courses = [
    AcademyCourse(
      id: 'course_sword',
      title: '검술학 실습',
      description: '기초 검격과 체력을 다듬어 힘(STR)·체력(VIT)을 키웁니다.',
      primaryStat: StatType.strength,
      secondaryStat: StatType.vitality,
      successChance: 0.60,
    ),
    AcademyCourse(
      id: 'course_magic',
      title: '마법 이론과 실습',
      description: '마력 제어 술식을 익혀 지능(INT)을 집중적으로 성장시킵니다.',
      primaryStat: StatType.intelligence,
      secondaryStat: StatType.wisdom,
      successChance: 0.58,
    ),
    AcademyCourse(
      id: 'course_history',
      title: '에테르니아 역사학',
      description: '천공의 낙성과 고대 문명을 배우며 지혜와 역사 도감 단서를 얻습니다.',
      primaryStat: StatType.wisdom,
      secondaryStat: StatType.intelligence,
      successChance: 0.65,
      codexHintId: 'history_heavenly_fall',
      codexHintCategory: 'history',
    ),
    AcademyCourse(
      id: 'course_theology',
      title: '신학 및 치유 명상',
      description: '신앙과 정신 수양을 통해 정신력(WIS)과 생존 의지를 기릅니다.',
      primaryStat: StatType.wisdom,
      secondaryStat: StatType.vitality,
      successChance: 0.64,
    ),
    AcademyCourse(
      id: 'course_alchemy',
      title: '연금술 공방',
      description: '약초 배합과 마도 도구를 다루며 민첩·지능과 용돈을 얻습니다.',
      primaryStat: StatType.intelligence,
      secondaryStat: StatType.dexterity,
      successChance: 0.56,
      codexHintId: 'item_healing_potion',
      codexHintCategory: 'item',
      goldRewardOnSuccess: 12,
    ),
    AcademyCourse(
      id: 'course_exploration',
      title: '야외 탐험학',
      description: '독도와 회피 기동을 훈련해 민첩·체력과 지역 단서를 쌓습니다.',
      primaryStat: StatType.dexterity,
      secondaryStat: StatType.vitality,
      successChance: 0.60,
      codexHintId: 'region_arcadia',
      codexHintCategory: 'region',
    ),
    AcademyCourse(
      id: 'course_commerce',
      title: '상업과 화폐학',
      description: '거래와 시세를 배워 민첩·정신력과 아르바이트 보수를 챙깁니다.',
      primaryStat: StatType.dexterity,
      secondaryStat: StatType.wisdom,
      successChance: 0.66,
      goldRewardOnSuccess: 18,
    ),
  ];

  static const List<AcademyBreakActivity> breakActivities = [
    AcademyBreakActivity(
      id: 'break_str',
      title: '방학 집중: 검술 합숙',
      description: '방학 내내 힘(STR)을 집중 단련해 크게 끌어올립니다.',
      focusStat: StatType.strength,
    ),
    AcademyBreakActivity(
      id: 'break_vit',
      title: '방학 집중: 기초 체력 합숙',
      description: '체력(VIT)을 집중 훈련해 생존 기반을 다집니다.',
      focusStat: StatType.vitality,
    ),
    AcademyBreakActivity(
      id: 'break_dex',
      title: '방학 집중: 기동 · 회피 연습',
      description: '민첩(DEX)을 집중적으로 단련합니다.',
      focusStat: StatType.dexterity,
    ),
    AcademyBreakActivity(
      id: 'break_int',
      title: '방학 집중: 대도서관 독학',
      description: '지능(INT)과 마법 지식을 깊이 쌓습니다.',
      focusStat: StatType.intelligence,
    ),
    AcademyBreakActivity(
      id: 'break_wis',
      title: '방학 집중: 대성당 명상',
      description: '정신력(WIS)과 신앙을 집중 수양합니다.',
      focusStat: StatType.wisdom,
    ),
    AcademyBreakActivity(
      id: 'break_codex_hill',
      title: '소규모 탐험: 아카데미 뒷산',
      description: '도감을 채우기 위해 뒷산의 약초와 마물 흔적을 조사합니다.',
      isCodexExpedition: true,
      codexTargetId: 'monster_forest_slime',
      codexTargetCategory: 'monster',
      goldBonus: 14,
    ),
    AcademyBreakActivity(
      id: 'break_codex_library',
      title: '소규모 탐험: 왕도 고서점가',
      description: '고대 문명과 왕국 건국에 관한 도감 단서를 수집합니다.',
      isCodexExpedition: true,
      codexTargetId: 'history_ancient_civilization',
      codexTargetCategory: 'history',
      goldBonus: 10,
    ),
  ];

  static const List<AcademyFestivalEvent> monthlyFestivals = [
    AcademyFestivalEvent(
      id: 'festival_march_ball',
      month: 3,
      title: '3월의 봄 무도회',
      description:
          '화사한 꽃잎이 흩날리는 왕립 아카데미 봄 무도회가 열렸다. 귀족과 평민 생도가 어우러진 밤, 당신은 어떻게 시간을 보낼까?',
      choices: [
        AcademyFestivalChoice(
          id: 'ball_dance',
          label: '동기들과 춤을 추며 친교를 쌓는다',
          resultText: '어색한 첫 스텝을 지나 웃음이 터져 나왔고, 동기 엘레나와 부쩍 가까워졌다.',
          statDeltas: {StatType.dexterity: 0.6, StatType.wisdom: 0.4},
          socialDelta: 1,
          relationshipTarget: 'npc_elena',
          relationshipDelta: 2,
          codexId: 'npc_elena',
          codexCategory: 'character',
        ),
        AcademyFestivalChoice(
          id: 'ball_terrace',
          label: '조용한 테라스에서 고요히 밤하늘을 본다',
          resultText: '시끌벅적한 연회장을 벗어나 마음을 다듬으며 맑은 정신력을 얻었다.',
          statDeltas: {StatType.wisdom: 0.9, StatType.intelligence: 0.3},
        ),
        AcademyFestivalChoice(
          id: 'ball_noble_chat',
          label: '귀족 생도들의 대화를 엿들으며 인맥을 노린다',
          resultText: '왕실 주변의 미묘한 기류를 파악하고 소정의 후원금을 얻었다.',
          statDeltas: {StatType.intelligence: 0.5},
          goldDelta: 20,
          socialDelta: 1,
        ),
      ],
    ),
    AcademyFestivalEvent(
      id: 'festival_may_tournament',
      month: 5,
      title: '5월의 교내 모의 대항전',
      description:
          '봄학기의 실력을 겨루는 모의 대항전이 시작되었다. 연무장의 함성이 아카데미 전체에 울린다.',
      choices: [
        AcademyFestivalChoice(
          id: 'tour_front',
          label: '정면으로 맞서 실력을 시험한다',
          resultText: '격렬한 공방 끝에 실전 감각과 완력이 크게 자랐다.',
          statDeltas: {StatType.strength: 1.0, StatType.vitality: 0.6},
          socialDelta: 1,
        ),
        AcademyFestivalChoice(
          id: 'tour_tactics',
          label: '상대의 움직임을 분석하며 영리하게 싸운다',
          resultText: '허점을 파고든 침착한 경기 운영으로 교수진의 눈도장을 받았다.',
          statDeltas: {StatType.dexterity: 0.7, StatType.intelligence: 0.7},
        ),
        AcademyFestivalChoice(
          id: 'tour_support',
          label: '관람석에서 부상자를 돌보며 흐름을 기록한다',
          resultText: '타인의 기술을 꼼꼼히 분석해 지혜를 넓혔고 감사 사례를 받았다.',
          statDeltas: {StatType.wisdom: 0.8},
          goldDelta: 15,
        ),
      ],
    ),
    AcademyFestivalEvent(
      id: 'festival_oct_lantern',
      month: 10,
      title: '10월의 가을 학술제 · 등불 축제',
      description:
          '수확의 계절을 기념해 교정에 수백 개의 등불이 켜졌다. 연구 발표장과 야시장이 함께 북적인다.',
      choices: [
        AcademyFestivalChoice(
          id: 'oct_research',
          label: '그동안 정리한 연구 노트를 발표한다',
          resultText: '교수진의 호평 속에 장학금과 지적 성취를 동시에 거머쥐었다.',
          statDeltas: {StatType.intelligence: 1.1},
          goldDelta: 25,
          codexId: 'npc_leonhardt',
          codexCategory: 'character',
        ),
        AcademyFestivalChoice(
          id: 'oct_market',
          label: '야시장 구석에서 낡은 서적과 약초를 찾는다',
          resultText: '값싼 가격에 오래된 기록과 약초 조각을 건졌다.',
          statDeltas: {StatType.dexterity: 0.5, StatType.wisdom: 0.5},
          codexId: 'item_magic_stone',
          codexCategory: 'item',
        ),
      ],
    ),
    AcademyFestivalEvent(
      id: 'festival_dec_exam',
      month: 12,
      title: '12월의 학년말 종합 평가',
      description:
          '한 해 동안 쌓아 온 학업과 실기를 검증하는 학년말 평가의 날이 밝았다.',
      choices: [
        AcademyFestivalChoice(
          id: 'dec_full',
          label: '전력을 다해 실기와 필기 모두 응시한다',
          resultText: '긴장 속에서 한 해의 결실을 증명해 능력치와 평판이 크게 올랐다.',
          statDeltas: {
            StatType.strength: 0.4,
            StatType.vitality: 0.4,
            StatType.intelligence: 0.5,
            StatType.wisdom: 0.4,
          },
          socialDelta: 1,
          goldDelta: 20,
        ),
        AcademyFestivalChoice(
          id: 'dec_safe',
          label: '무리하지 않고 안정적인 점수만 확보한다',
          resultText: '체력을 아끼며 무난하게 한 학년을 마무리했다.',
          statDeltas: {StatType.vitality: 0.6, StatType.wisdom: 0.4},
        ),
      ],
    ),
  ];

  AcademyCourse? findCourse(String id) {
    for (final c in courses) {
      if (c.id == id) return c;
    }
    return null;
  }

  AcademyBreakActivity? findBreakActivity(String id) {
    for (final a in breakActivities) {
      if (a.id == id) return a;
    }
    return null;
  }

  AcademyFestivalEvent? pendingFestivalFor(Character character) {
    if (character.academyPhase != AcademyPhase.enrolled) return null;
    final key = '${character.age}_${character.month}';
    if (character.triggeredSeasonEventKeys.contains(key)) return null;
    for (final fest in monthlyFestivals) {
      if (fest.month == character.month) return fest;
    }
    return null;
  }

  /// 새 학년(3월) 전환 시 1줄 안내 문구를 반환한다.
  String newSchoolYearBanner(int academyYear) {
    return switch (academyYear) {
      2 => '2학년이 되어서 신기한 마음이 든다.',
      3 => '3학년이 되어 아카데미의 공기가 한층 무게감 있게 느껴진다.',
      4 => '졸업을 앞둔 4학년, 마지막 아카데미의 봄이 찾아왔다.',
      _ => '$academyYear학년의 새 학기가 시작되었다.',
    };
  }
}
