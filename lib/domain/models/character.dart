import '../config/game_config.dart';
import 'chronicle_entry.dart';
import 'stats.dart';

/// 연간 이벤트 진행 상태 (구상안 6.3).
enum EventStatus {
  requiredPending('required_pending'),
  deferrable('deferrable'),
  completed('completed'),
  expired('expired');

  const EventStatus(this.id);

  final String id;

  static EventStatus fromId(String id) {
    return EventStatus.values.firstWhere(
      (status) => status.id == id,
      orElse: () => EventStatus.requiredPending,
    );
  }
}

/// 캐릭터에 할당된 개별 이벤트의 런타임 상태 (구상안 15.4).
class CharacterEventState {
  const CharacterEventState({
    required this.eventId,
    required this.status,
    required this.appearedAtAge,
    this.deferCount = 0,
    this.deadline,
    this.result,
  });

  factory CharacterEventState.fromJson(Map<String, dynamic> json) {
    return CharacterEventState(
      eventId: json['eventId'] as String,
      status: EventStatus.fromId(json['status'] as String),
      appearedAtAge: json['appearedAtAge'] as int,
      deferCount: json['deferCount'] as int? ?? 0,
      deadline: json['deadline'] as int?,
      result: json['result'] as String?,
    );
  }

  final String eventId;
  final EventStatus status;
  final int appearedAtAge;
  final int deferCount;
  final int? deadline;
  final String? result;

  bool get isPending =>
      status == EventStatus.requiredPending || status == EventStatus.deferrable;

  CharacterEventState copyWith({
    EventStatus? status,
    int? deferCount,
    int? deadline,
    String? result,
  }) {
    return CharacterEventState(
      eventId: eventId,
      status: status ?? this.status,
      appearedAtAge: appearedAtAge,
      deferCount: deferCount ?? this.deferCount,
      deadline: deadline ?? this.deadline,
      result: result ?? this.result,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'eventId': eventId,
      'status': status.id,
      'appearedAtAge': appearedAtAge,
      'deferCount': deferCount,
      'deadline': deadline,
      'result': result,
    };
  }
}

/// 현재 인생(런)의 상태.
enum RunStatus {
  active('active'),
  ended('ended'),
  died('died'),
  retired('retired');

  const RunStatus(this.id);

  final String id;

  static RunStatus fromId(String id) {
    return RunStatus.values.firstWhere(
      (status) => status.id == id,
      orElse: () => RunStatus.active,
    );
  }
}

/// 왕립 아카데미 소속 상태 (아카데미는 연간 이벤트 루프에 포함된다).
enum AcademyPhase {
  enrolled('enrolled', '재학 중'),
  graduated('graduated', '졸업');

  const AcademyPhase(this.id, this.label);

  final String id;
  final String label;

  static AcademyPhase fromId(String id) {
    return AcademyPhase.values.firstWhere(
      (phase) => phase.id == id,
      orElse: () => AcademyPhase.enrolled,
    );
  }
}

/// 왕립 아카데미 학기/방학 구분.
enum AcademyTerm {
  springSemester('spring', '1학기'),
  summerBreak('summer_break', '여름 방학'),
  fallSemester('fall', '2학기'),
  winterBreak('winter_break', '겨울 방학');

  const AcademyTerm(this.id, this.label);

  final String id;
  final String label;

  bool get isBreak =>
      this == AcademyTerm.summerBreak || this == AcademyTerm.winterBreak;

  static AcademyTerm fromMonth(int month) {
    if (month >= 3 && month <= 6) return AcademyTerm.springSemester;
    if (month >= 7 && month <= 8) return AcademyTerm.summerBreak;
    if (month >= 9 && month <= 12) return AcademyTerm.fallSemester;
    return AcademyTerm.winterBreak;
  }
}

/// 학기 성적표 기록 (방학 진입 시 중간·기말 + 직업 주/보조 능력치 기반 산출).
class SemesterReportCard {
  const SemesterReportCard({
    required this.reportKey,
    required this.academyYear,
    required this.termLabel,
    required this.midScore,
    required this.finalExamScore,
    required this.statScore,
    required this.totalScore,
    required this.grade,
    required this.goldDelta,
    required this.passionDelta,
    required this.socialDelta,
    required this.comment,
  });

  factory SemesterReportCard.fromJson(Map<String, dynamic> json) {
    return SemesterReportCard(
      reportKey: json['reportKey'] as String,
      academyYear: json['academyYear'] as int,
      termLabel: json['termLabel'] as String,
      midScore: json['midScore'] as int,
      finalExamScore: json['finalExamScore'] as int,
      statScore: json['statScore'] as int,
      totalScore: (json['totalScore'] as num).toDouble(),
      grade: json['grade'] as String,
      goldDelta: json['goldDelta'] as int? ?? 0,
      passionDelta: json['passionDelta'] as int? ?? 0,
      socialDelta: json['socialDelta'] as int? ?? 0,
      comment: json['comment'] as String? ?? '',
    );
  }

  final String reportKey;
  final int academyYear;
  final String termLabel;
  final int midScore;
  final int finalExamScore;
  final int statScore;
  final double totalScore;
  final String grade;
  final int goldDelta;
  final int passionDelta;
  final int socialDelta;
  final String comment;

  Map<String, dynamic> toJson() {
    return {
      'reportKey': reportKey,
      'academyYear': academyYear,
      'termLabel': termLabel,
      'midScore': midScore,
      'finalExamScore': finalExamScore,
      'statScore': statScore,
      'totalScore': totalScore,
      'grade': grade,
      'goldDelta': goldDelta,
      'passionDelta': passionDelta,
      'socialDelta': socialDelta,
      'comment': comment,
    };
  }
}

/// 캐릭터 개인 데이터 모델 (구상안 3.2, 15.4).
///
/// 계정 메타 데이터(`AccountProgress`)와 엄격히 분리해 저장한다.
/// [mainStats]는 캐릭터 생성 시 정확히 2개로 고정되며 [copyWith]로도 변경할 수 없다.
class Character {
  Character({
    required this.id,
    required this.name,
    required this.raceId,
    required this.classId,
    required this.age,
    required this.stats,
    required List<StatType> mainStats,
    required List<String> traitIds,
    required this.createdAt,
    this.academyPhase = AcademyPhase.enrolled,
    this.gold = 0,
    this.socialStatus = 0,
    List<String> inventory = const [],
    Map<String, String> equipment = const {},
    Map<String, int> relationships = const {},
    Set<String> flags = const {},
    List<CharacterEventState> eventStates = const [],
    List<ChronicleEntry> chronicle = const [],
    List<String> pendingFollowUpIds = const [],
    this.activeSpecialRouteId,
    Set<String> failedSpecialRoutes = const {},
    Map<String, int> routeLastStepAge = const {},
    Map<String, Stats> routeBaselineStats = const {},
    this.runStatus = RunStatus.active,
    this.endingId,
    this.isAcademyTopGraduate = false,
    this.codexCurrencyEarned = 0,
    this.month = GameConfig.academyStartMonth,
    this.day = 1,
    this.timetableTermKey = -1,
    List<String> timetableCourseIds = const [],
    this.activeBreakActivityId,
    this.promotedClassId,
    this.activePromotionQuestId,
    this.promotionStartedDayCount,
    this.promotionTargetStatValue,
    this.lastSeasonBanner,
    List<String> triggeredSeasonEventKeys = const [],
    this.passion = GameConfig.initialPassion,
    Map<String, int> examScores = const {},
    List<SemesterReportCard> reportCards = const [],
    List<String> shownReportTermKeys = const [],
    Set<String> burnedOutExamKeys = const {},
    Map<String, int> academyStorySteps = const {},
    Map<String, int> academyStoryLastDay = const {},
    Set<String> academyTitles = const {},
    this.graduationCeremonyDone = false,
  }) : mainStats = _validateMainStats(mainStats),
       traitIds = List.unmodifiable(traitIds),
       inventory = List.unmodifiable(inventory),
       equipment = Map.unmodifiable(equipment),
       relationships = Map.unmodifiable(relationships),
       flags = Set.unmodifiable(flags),
       eventStates = List.unmodifiable(eventStates),
       chronicle = List.unmodifiable(chronicle),
       pendingFollowUpIds = List.unmodifiable(pendingFollowUpIds),
       failedSpecialRoutes = Set.unmodifiable(failedSpecialRoutes),
       routeLastStepAge = Map.unmodifiable(routeLastStepAge),
       routeBaselineStats = Map.unmodifiable(routeBaselineStats),
       timetableCourseIds = List.unmodifiable(timetableCourseIds),
       triggeredSeasonEventKeys = List.unmodifiable(triggeredSeasonEventKeys),
       examScores = Map.unmodifiable(examScores),
       reportCards = List.unmodifiable(reportCards),
       shownReportTermKeys = List.unmodifiable(shownReportTermKeys),
       burnedOutExamKeys = Set.unmodifiable(burnedOutExamKeys),
       academyStorySteps = Map.unmodifiable(academyStorySteps),
       academyStoryLastDay = Map.unmodifiable(academyStoryLastDay),
       academyTitles = Set.unmodifiable(academyTitles);

  factory Character.fromJson(Map<String, dynamic> json) {
    final rawMainStats = json['mainStats'] as List<dynamic>? ?? const [];
    final rawTraits = json['traitIds'] as List<dynamic>? ?? const [];
    final rawInventory = json['inventory'] as List<dynamic>? ?? const [];
    final rawEquipment =
        json['equipment'] as Map<String, dynamic>? ?? const {};
    final rawRelationships =
        json['relationships'] as Map<String, dynamic>? ?? const {};
    final rawFlags = json['flags'] as List<dynamic>? ?? const [];
    final rawEvents = json['eventStates'] as List<dynamic>? ?? const [];
    final rawChronicle = json['chronicle'] as List<dynamic>? ?? const [];
    final rawFollowUps = json['pendingFollowUpIds'] as List<dynamic>? ?? const [];
    final rawFailedRoutes =
        json['failedSpecialRoutes'] as List<dynamic>? ?? const [];
    final rawRouteAges =
        json['routeLastStepAge'] as Map<String, dynamic>? ?? const {};
    final rawRouteBaselines =
        json['routeBaselineStats'] as Map<String, dynamic>? ?? const {};
    final rawTimetable =
        json['timetableCourseIds'] as List<dynamic>? ?? const [];
    final rawSeasonKeys =
        json['triggeredSeasonEventKeys'] as List<dynamic>? ?? const [];
    final rawExamScores =
        json['examScores'] as Map<String, dynamic>? ?? const {};
    final rawReportCards =
        json['reportCards'] as List<dynamic>? ?? const [];
    final rawShownReports =
        json['shownReportTermKeys'] as List<dynamic>? ?? const [];
    final rawBurnedExams =
        json['burnedOutExamKeys'] as List<dynamic>? ?? const [];
    final rawAcademySteps =
        json['academyStorySteps'] as Map<String, dynamic>? ?? const {};
    final rawAcademyLastDay =
        json['academyStoryLastDay'] as Map<String, dynamic>? ?? const {};
    final rawAcademyTitles =
        json['academyTitles'] as List<dynamic>? ?? const [];

    return Character(
      id: json['id'] as String,
      name: json['name'] as String,
      raceId: json['raceId'] as String,
      classId: json['classId'] as String,
      age: json['age'] as int,
      academyPhase: AcademyPhase.fromId(
        json['academyPhase'] as String? ?? AcademyPhase.enrolled.id,
      ),
      stats: Stats.fromJson(json['stats'] as Map<String, dynamic>),
      mainStats: rawMainStats
          .map((item) => StatType.fromId(item.toString()))
          .toList(),
      traitIds: rawTraits.map((item) => item.toString()).toList(),
      gold: json['gold'] as int? ?? 0,
      socialStatus: json['socialStatus'] as int? ?? 0,
      inventory: rawInventory.map((item) => item.toString()).toList(),
      equipment: rawEquipment.map(
        (key, value) => MapEntry(key, value.toString()),
      ),
      relationships: rawRelationships.map(
        (key, value) => MapEntry(key, (value as num).toInt()),
      ),
      flags: rawFlags.map((item) => item.toString()).toSet(),
      eventStates: rawEvents
          .map(
            (item) =>
                CharacterEventState.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      chronicle: rawChronicle
          .map((item) => ChronicleEntry.fromJson(item as Map<String, dynamic>))
          .toList(),
      pendingFollowUpIds: rawFollowUps.map((item) => item.toString()).toList(),
      activeSpecialRouteId: json['activeSpecialRouteId'] as String?,
      failedSpecialRoutes:
          rawFailedRoutes.map((item) => item.toString()).toSet(),
      routeLastStepAge: rawRouteAges.map(
        (key, value) => MapEntry(key, (value as num).toInt()),
      ),
      routeBaselineStats: rawRouteBaselines.map(
        (key, value) =>
            MapEntry(key, Stats.fromJson(value as Map<String, dynamic>)),
      ),
      runStatus: RunStatus.fromId(
        json['runStatus'] as String? ?? RunStatus.active.id,
      ),
      endingId: json['endingId'] as String?,
      isAcademyTopGraduate: json['isAcademyTopGraduate'] as bool? ?? false,
      codexCurrencyEarned: json['codexCurrencyEarned'] as int? ?? 0,
      month: json['month'] as int? ?? GameConfig.academyStartMonth,
      day: json['day'] as int? ?? 1,
      timetableTermKey: json['timetableTermKey'] as int? ?? -1,
      timetableCourseIds: rawTimetable.map((e) => e.toString()).toList(),
      activeBreakActivityId: json['activeBreakActivityId'] as String?,
      promotedClassId: json['promotedClassId'] as String?,
      activePromotionQuestId: json['activePromotionQuestId'] as String?,
      promotionStartedDayCount: json['promotionStartedDayCount'] as int?,
      promotionTargetStatValue:
          (json['promotionTargetStatValue'] as num?)?.toDouble(),
      lastSeasonBanner: json['lastSeasonBanner'] as String?,
      triggeredSeasonEventKeys:
          rawSeasonKeys.map((e) => e.toString()).toList(),
      passion: (json['passion'] as int? ?? GameConfig.initialPassion).clamp(
        GameConfig.minPassion,
        GameConfig.maxPassion,
      ),
      examScores: rawExamScores.map(
        (key, value) => MapEntry(key, (value as num).toInt()),
      ),
      reportCards: rawReportCards
          .map(
            (e) => SemesterReportCard.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
      shownReportTermKeys:
          rawShownReports.map((e) => e.toString()).toList(),
      burnedOutExamKeys: rawBurnedExams.map((e) => e.toString()).toSet(),
      academyStorySteps: rawAcademySteps.map(
        (key, value) => MapEntry(key, (value as num).toInt()),
      ),
      academyStoryLastDay: rawAcademyLastDay.map(
        (key, value) => MapEntry(key, (value as num).toInt()),
      ),
      academyTitles: rawAcademyTitles.map((e) => e.toString()).toSet(),
      graduationCeremonyDone: json['graduationCeremonyDone'] as bool? ?? false,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  final String id;
  final String name;
  final String raceId;
  final String classId;
  final int age;
  final AcademyPhase academyPhase;
  final Stats stats;

  /// 해당 인생 동안 변경할 수 없는 주력 능력치 2개.
  final List<StatType> mainStats;
  final List<String> traitIds;
  final int gold;
  final int socialStatus;
  final List<String> inventory;
  final Map<String, String> equipment;
  final Map<String, int> relationships;
  final Set<String> flags;
  final List<CharacterEventState> eventStates;
  final List<ChronicleEntry> chronicle;
  final List<String> pendingFollowUpIds;

  /// 현재 진행 중인 장기 특수 루트 ID (null이면 자유 상태).
  final String? activeSpecialRouteId;

  /// 이번 인생에서 실패·포기한 특수 루트 목록 (다음 인생에서는 재도전 가능).
  final Set<String> failedSpecialRoutes;

  /// 각 특수/메인 루트의 직전 소챕터를 진행한 나이 (연속 진행 방지 쿨다운용).
  final Map<String, int> routeLastStepAge;

  /// 각 루트의 직전 소챕터 완료 시점 능력치 스냅샷 (상대 +N 성장 조건 판정용).
  final Map<String, Stats> routeBaselineStats;
  final RunStatus runStatus;
  final String? endingId;
  final bool isAcademyTopGraduate;

  /// 이번 인생에서 도감 완성으로 획득한 누적 환생 재화.
  final int codexCurrencyEarned;

  /// 매월 30일 달력 기준 현재 월(1~12)과 일(1~30).
  final int month;
  final int day;

  /// 현재 시간표·방학 활동이 배정된 학기 키 (`age * 10 + term.index`).
  final int timetableTermKey;
  final List<String> timetableCourseIds;
  final String? activeBreakActivityId;

  /// 전직 및 전직 퀘스트 상태.
  final String? promotedClassId;
  final String? activePromotionQuestId;
  final int? promotionStartedDayCount;
  final double? promotionTargetStatValue;

  /// 새 학년 전환 안내 및 이미 발생한 계절 행사 키 목록.
  final String? lastSeasonBanner;
  final List<String> triggeredSeasonEventKeys;

  /// 열정 수치 (0~100). 20 이하로 떨어지면 번아웃으로 한 달(30일)을 잃는다.
  final int passion;

  /// 중간·기말고사 점수, 학기 성적표 기록, 번아웃 결시 키.
  final Map<String, int> examScores;
  final List<SemesterReportCard> reportCards;
  final List<String> shownReportTermKeys;
  final Set<String> burnedOutExamKeys;

  /// 아카데미 장기 스토리별 진행 단계·직전 완료 일수·획득한 졸업 칭호 목록.
  final Map<String, int> academyStorySteps;
  final Map<String, int> academyStoryLastDay;
  final Set<String> academyTitles;
  final bool graduationCeremonyDone;
  final DateTime createdAt;

  String get formattedDate => '$month월 $day일';

  int get academyYear =>
      (age - GameConfig.startingAge + 1).clamp(1, 9);

  AcademyTerm get academyTerm => AcademyTerm.fromMonth(month);

  int get termKey => age * 10 + academyTerm.index;

  int get totalDaysElapsed =>
      ((age - GameConfig.startingAge) * GameConfig.daysPerYear) +
      ((month - 1) * GameConfig.daysPerMonth) +
      (day - 1);

  bool get needsTimetableSelection =>
      academyPhase == AcademyPhase.enrolled &&
      !academyTerm.isBreak &&
      (timetableTermKey != termKey || timetableCourseIds.isEmpty);

  bool get needsBreakChoice =>
      academyPhase == AcademyPhase.enrolled &&
      academyTerm.isBreak &&
      timetableTermKey != termKey;

  bool get hasActiveSpecialRoute => activeSpecialRouteId != null;

  bool isMainStat(StatType stat) => mainStats.contains(stat);

  bool get isAcademyPrologueFinished =>
      flags.contains(GameConfig.academyPrologueDoneFlag) ||
      flags.contains(GameConfig.academyPrologueSkippedFlag);

  /// 현재 나이(연도)에 새로 배정된 이벤트 목록.
  List<CharacterEventState> get currentYearEvents =>
      eventStates.where((e) => e.appearedAtAge == age).toList();

  /// 이전 연도에서 보류되어 이월된 미완료 이벤트 목록.
  List<CharacterEventState> get deferredEvents => eventStates
      .where((e) => e.appearedAtAge < age && e.status == EventStatus.deferrable)
      .toList();

  /// 필수 미완료 이벤트가 하나라도 있으면 다음 해로 넘어갈 수 없다.
  bool get hasUnresolvedRequiredEvents => eventStates.any(
    (e) => e.status == EventStatus.requiredPending && e.appearedAtAge <= age,
  );

  /// 주력 능력치([mainStats])는 인생 동안 고정이므로 의도적으로 copyWith에서 제외한다.
  Character copyWith({
    String? name,
    String? raceId,
    String? classId,
    int? age,
    AcademyPhase? academyPhase,
    Stats? stats,
    List<String>? traitIds,
    int? gold,
    int? socialStatus,
    List<String>? inventory,
    Map<String, String>? equipment,
    Map<String, int>? relationships,
    Set<String>? flags,
    List<CharacterEventState>? eventStates,
    List<ChronicleEntry>? chronicle,
    List<String>? pendingFollowUpIds,
    String? activeSpecialRouteId,
    bool clearActiveSpecialRoute = false,
    Set<String>? failedSpecialRoutes,
    Map<String, int>? routeLastStepAge,
    Map<String, Stats>? routeBaselineStats,
    RunStatus? runStatus,
    String? endingId,
    bool clearEndingId = false,
    bool? isAcademyTopGraduate,
    int? codexCurrencyEarned,
    int? month,
    int? day,
    int? timetableTermKey,
    List<String>? timetableCourseIds,
    String? activeBreakActivityId,
    bool clearActiveBreakActivity = false,
    String? promotedClassId,
    String? activePromotionQuestId,
    bool clearActivePromotionQuest = false,
    int? promotionStartedDayCount,
    double? promotionTargetStatValue,
    String? lastSeasonBanner,
    bool clearLastSeasonBanner = false,
    List<String>? triggeredSeasonEventKeys,
    int? passion,
    Map<String, int>? examScores,
    List<SemesterReportCard>? reportCards,
    List<String>? shownReportTermKeys,
    Set<String>? burnedOutExamKeys,
    Map<String, int>? academyStorySteps,
    Map<String, int>? academyStoryLastDay,
    Set<String>? academyTitles,
    bool? graduationCeremonyDone,
  }) {
    return Character(
      id: id,
      name: name ?? this.name,
      raceId: raceId ?? this.raceId,
      classId: classId ?? this.classId,
      age: age ?? this.age,
      academyPhase: academyPhase ?? this.academyPhase,
      stats: stats ?? this.stats,
      mainStats: mainStats,
      traitIds: traitIds ?? this.traitIds,
      gold: gold ?? this.gold,
      socialStatus: socialStatus ?? this.socialStatus,
      inventory: inventory ?? this.inventory,
      equipment: equipment ?? this.equipment,
      relationships: relationships ?? this.relationships,
      flags: flags ?? this.flags,
      eventStates: eventStates ?? this.eventStates,
      chronicle: chronicle ?? this.chronicle,
      pendingFollowUpIds: pendingFollowUpIds ?? this.pendingFollowUpIds,
      activeSpecialRouteId: clearActiveSpecialRoute
          ? null
          : (activeSpecialRouteId ?? this.activeSpecialRouteId),
      failedSpecialRoutes: failedSpecialRoutes ?? this.failedSpecialRoutes,
      routeLastStepAge: routeLastStepAge ?? this.routeLastStepAge,
      routeBaselineStats: routeBaselineStats ?? this.routeBaselineStats,
      runStatus: runStatus ?? this.runStatus,
      endingId: clearEndingId ? null : (endingId ?? this.endingId),
      isAcademyTopGraduate: isAcademyTopGraduate ?? this.isAcademyTopGraduate,
      codexCurrencyEarned: codexCurrencyEarned ?? this.codexCurrencyEarned,
      month: month ?? this.month,
      day: day ?? this.day,
      timetableTermKey: timetableTermKey ?? this.timetableTermKey,
      timetableCourseIds: timetableCourseIds ?? this.timetableCourseIds,
      activeBreakActivityId: clearActiveBreakActivity
          ? null
          : (activeBreakActivityId ?? this.activeBreakActivityId),
      promotedClassId: promotedClassId ?? this.promotedClassId,
      activePromotionQuestId: clearActivePromotionQuest
          ? null
          : (activePromotionQuestId ?? this.activePromotionQuestId),
      promotionStartedDayCount: clearActivePromotionQuest
          ? null
          : (promotionStartedDayCount ?? this.promotionStartedDayCount),
      promotionTargetStatValue: clearActivePromotionQuest
          ? null
          : (promotionTargetStatValue ?? this.promotionTargetStatValue),
      lastSeasonBanner: clearLastSeasonBanner
          ? null
          : (lastSeasonBanner ?? this.lastSeasonBanner),
      triggeredSeasonEventKeys:
          triggeredSeasonEventKeys ?? this.triggeredSeasonEventKeys,
      passion: passion ?? this.passion,
      examScores: examScores ?? this.examScores,
      reportCards: reportCards ?? this.reportCards,
      shownReportTermKeys: shownReportTermKeys ?? this.shownReportTermKeys,
      burnedOutExamKeys: burnedOutExamKeys ?? this.burnedOutExamKeys,
      academyStorySteps: academyStorySteps ?? this.academyStorySteps,
      academyStoryLastDay: academyStoryLastDay ?? this.academyStoryLastDay,
      academyTitles: academyTitles ?? this.academyTitles,
      graduationCeremonyDone:
          graduationCeremonyDone ?? this.graduationCeremonyDone,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'raceId': raceId,
      'classId': classId,
      'age': age,
      'academyPhase': academyPhase.id,
      'stats': stats.toJson(),
      'mainStats': mainStats.map((stat) => stat.id).toList(),
      'traitIds': traitIds,
      'gold': gold,
      'socialStatus': socialStatus,
      'inventory': inventory,
      'equipment': equipment,
      'relationships': relationships,
      'flags': flags.toList(),
      'eventStates': eventStates.map((e) => e.toJson()).toList(),
      'chronicle': chronicle.map((c) => c.toJson()).toList(),
      'pendingFollowUpIds': pendingFollowUpIds,
      'activeSpecialRouteId': activeSpecialRouteId,
      'failedSpecialRoutes': failedSpecialRoutes.toList(),
      'routeLastStepAge': routeLastStepAge,
      'routeBaselineStats': routeBaselineStats.map(
        (key, value) => MapEntry(key, value.toJson()),
      ),
      'runStatus': runStatus.id,
      'endingId': endingId,
      'isAcademyTopGraduate': isAcademyTopGraduate,
      'codexCurrencyEarned': codexCurrencyEarned,
      'month': month,
      'day': day,
      'timetableTermKey': timetableTermKey,
      'timetableCourseIds': timetableCourseIds,
      'activeBreakActivityId': activeBreakActivityId,
      'promotedClassId': promotedClassId,
      'activePromotionQuestId': activePromotionQuestId,
      'promotionStartedDayCount': promotionStartedDayCount,
      'promotionTargetStatValue': promotionTargetStatValue,
      'lastSeasonBanner': lastSeasonBanner,
      'triggeredSeasonEventKeys': triggeredSeasonEventKeys,
      'passion': passion,
      'examScores': examScores,
      'reportCards': reportCards.map((c) => c.toJson()).toList(),
      'shownReportTermKeys': shownReportTermKeys,
      'burnedOutExamKeys': burnedOutExamKeys.toList(),
      'academyStorySteps': academyStorySteps,
      'academyStoryLastDay': academyStoryLastDay,
      'academyTitles': academyTitles.toList(),
      'graduationCeremonyDone': graduationCeremonyDone,
      'createdAt': createdAt.toUtc().toIso8601String(),
    };
  }

  static List<StatType> _validateMainStats(List<StatType> stats) {
    if (stats.length != GameConfig.mainStatSelectionCount) {
      throw ArgumentError(
        'Main stats must contain exactly ${GameConfig.mainStatSelectionCount} stats, got ${stats.length}.',
      );
    }
    if (stats.toSet().length != stats.length) {
      throw ArgumentError('Main stats must not contain duplicate values.');
    }
    return List.unmodifiable(stats);
  }
}
