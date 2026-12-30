/// Ethernia Chronicles의 기본 게임 규칙 상수.
///
/// 구상안 21장의 미정 항목 중 밸런스 조정 가능성이 있는 값은 모두 이곳에 모아둔다.
class GameConfig {
  const GameConfig._();

  static const String appTitle = 'Ethernia Chronicles';

  /// 캐릭터 생성 시 입학 나이 (아카데미 연간/주간 루프 포함).
  static const int startingAge = 15;
  static const int academyStartMonth = 3;

  /// 매월 30일 · 1년 12개월(360일) · 주간(7일) 진행 상수.
  static const int daysPerMonth = 30;
  static const int monthsPerYear = 12;
  static const int daysPerYear = daysPerMonth * monthsPerYear;
  static const int daysPerWeek = 7;
  static const int maxWeeklyActivities = 3;
  static const int maxTimetableCourses = 3;

  /// 나이가 들수록 마왕의 힘이 강해지며 몬스터 능력치가 상승하는 연간 배율.
  static const double monsterAnnualPowerScale = 0.032;

  /// 전직 퀘스트 기본 조건.
  static const int promotionMinAge = 19;
  static const double promotionTriggerStatThreshold = 15.0;
  static const int promotionMinQuestDays = 56;
  static const double promotionStatGainRequired = 6.0;
  static const double promotionMinimumTargetStat = 24.0;

  /// 열정(Passion) · 번아웃 · 휴식 상수.
  static const int initialPassion = 80;
  static const int minPassion = 0;
  static const int maxPassion = 100;
  static const int burnoutPassionThreshold = 20;
  static const int burnoutSkipDays = 30;
  static const int burnoutRecoveredPassion = 55;
  static const int passionCostPerCourse = 6;
  static const int passionCostPerGrowth = 7;
  static const int passionCostPerLongEvent = 8;
  static const int passionCostPerDaily = 4;
  static const int passionCostPerAcademyStory = 6;
  static const int passionRestRecovery = 14;

  /// 왕립 아카데미 졸업 나이 기본 제안값 (추후 기획 확정에 따라 조정 가능).
  static const int academyEndAge = 19;

  /// 아카데미 기간을 연간 이벤트 루프에 포함하는지 여부.
  static const bool academyIncludedInYearlyLoop = true;

  /// 초기 능력치 후보 규칙 (종족 보정치 없음).
  static const int initialStatTotal = 50;
  static const int initialStatMin = 6;
  static const int initialStatMax = 15;
  static const int statCandidateCount = 3;
  static const int mainStatSelectionCount = 2;

  /// 구상안 4.4 테스트 제안 성장 가중치 (성장·노화 로직에서 사용).
  static const double mainStatGrowthWeight = 2.0;
  static const double secondaryStatGrowthWeight = 1.0;

  /// 구상안 7.1~7.4 연령별 성장·노화 테스트 제안값 (추후 밸런스 조정 가능).
  static const int growthPhaseEndAge = 29;
  static const int mildAgingEndAge = 49;
  static const int heavyAgingEndAge = 69;
  static const double baseGrowthPerYear = 0.25;
  static const double growthVariance = 0.08;
  static const double baseDecline30To49 = 0.10;
  static const double baseDecline50To69 = 0.25;
  static const double baseDecline70Plus = 0.45;
  static const double agingVariance = 0.08;
  static const double minStatFloor = 1.0;

  /// 고령 자연사 판정 테스트 제안값 (엔딩 난이도 상향 반영).
  static const int naturalDeathCheckStartAge = 65;
  static const double naturalDeathBaseChance = 0.06;
  static const double naturalDeathAnnualIncrease = 0.035;

  /// 자동 전투 기본 계수, 최대 턴 수 및 자동 부활 체력 아이템 회복 비율.
  static const int maxBattleTurns = 12;
  static const double basePlayerHp = 36.0;
  static const double baseVitHpMultiplier = 3.2;
  static const double baseWisHpMultiplier = 0.6;
  static const double baseAtkMultiplier = 1.1;
  static const double baseDefVitMultiplier = 0.45;
  static const Map<String, double> reviveItemHealRatios = {
    'healing_potion': 0.50,
    'immortal_herb': 0.75,
    'sacred_chalice': 0.90,
  };
  static const Map<String, String> reviveItemLabels = {
    'healing_potion': '생명 회복약',
    'immortal_herb': '불사의 약초',
    'sacred_chalice': '신성한 성배',
  };

  /// 환생(누적 로그라이크 강화)·재화(극악/짜게 설정)·수석 졸업 특전(1회 비누적) 설정값.
  static const int reincarnationCost = 40;
  static const int rewardCurrencyEnding = 30;
  static const int rewardCurrencyRetired = 8;
  static const int rewardCurrencyDied = 5;
  static const double reincarnationStatBonus = 1.5;
  static const double reincarnationStatCap = 25.0;
  static const int reincarnationHpBonusPerLevel = 6;

  /// 도감 완성 시(마지막 단계 도달 시 1회) 지급하는 환생 재화 보상 (짜게 설정).
  static int codexCompletionReward(int maxLevel) {
    return switch (maxLevel) {
      <= 1 => 2,
      2 => 3,
      3 => 6,
      _ => 10,
    };
  }

  static const double academyTopGraduateStatSumThreshold = 62.0;
  static const int academyTopGraduateMinStatus = 3;
  static const double topGraduateAllStatBonus = 0.5;
  static const String academyTopGraduatePerkFlag = 'academy_top_graduate_perk';

  /// 구상안 6.2 연간 신규 이벤트 개수 확률 (제안값: 1개 65%, 2개 25%, 3개 10%).
  static const int eventCountOneWeight = 65;
  static const int eventCountTwoWeight = 25;
  static const int eventCountThreeWeight = 10;

  /// 보류 가능한 이월 이벤트 동시 보유 상한 (구상안 6.3).
  static const int maxActiveDeferredEvents = 5;

  /// 아카데미 프롤로그 진행 상태 플래그.
  static const String academyPrologueDoneFlag = 'academy_prologue_done';
  static const String academyPrologueSkippedFlag = 'academy_prologue_skipped';

  /// 저장 데이터 스키마 버전 (구상안 15.5).
  static const int currentSaveVersion = 1;
}
