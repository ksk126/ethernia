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

  /// 저장 데이터 스키마 버전 (구상안 15.5).
  static const int currentSaveVersion = 1;
}
