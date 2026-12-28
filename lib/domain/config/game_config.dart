/// Ethernia Chronicles의 기본 게임 규칙 상수.
///
/// 구상안 21장의 미정 항목 중 밸런스 조정 가능성이 있는 값은 모두 이곳에 모아둔다.
class GameConfig {
  const GameConfig._();

  static const String appTitle = 'Ethernia Chronicles';

  /// 캐릭터 생성 시 입학 나이 (아카데미 연간 이벤트 루프 포함).
  static const int startingAge = 15;

  /// 왕립 아카데미 졸업 나이 기본 제안값 (추후 기획 확정에 따라 조정 가능).
  static const int academyEndAge = 18;

  /// 아카데미 기간을 연간 이벤트 루프에 포함하는지 여부.
  static const bool academyIncludedInYearlyLoop = true;

  /// 초기 능력치 후보 규칙 (종족 보정치 없음).
  static const int initialStatTotal = 50;
  static const int initialStatMin = 6;
  static const int initialStatMax = 15;
  static const int statCandidateCount = 3;
  static const int mainStatSelectionCount = 2;

  /// 구상안 4.4 테스트 제안 성장 가중치 (3주차 성장·노화 로직에서 사용).
  static const double mainStatGrowthWeight = 2.0;
  static const double secondaryStatGrowthWeight = 1.0;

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
