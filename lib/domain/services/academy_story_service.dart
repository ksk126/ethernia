import '../config/game_config.dart';
import '../models/character.dart';
import '../models/stats.dart';
import 'random_provider.dart';

/// 아카데미 장기 스토리 분류.
enum AcademyStoryCategory {
  academic('학업'),
  major('전공'),
  social('사교'),
  character('인성'),
  secret('비밀'),
  vacation('방학'),
  special('특별');

  const AcademyStoryCategory(this.label);

  final String label;
}

/// 아카데미 스토리 단계 해금 조건 (능력치·지위·자금·호감도·교수/친구 유대·플래그·성적표·학년·대기 일수).
class AcademyStageCondition {
  const AcademyStageCondition({
    this.minYear,
    this.minStats = const {},
    this.minSocialStatus,
    this.minGold,
    this.minRelationships = const {},
    this.minAnyProfessorRelationship,
    this.minAnyFriendRelationship,
    this.minTotalPositiveRelationships,
    this.minCompletedEvents,
    this.minReportCards,
    this.requiredFlags = const [],
    this.minDaysSinceLastStep = 60,
  });

  final int? minYear;
  final Map<StatType, double> minStats;
  final int? minSocialStatus;
  final int? minGold;
  final Map<String, int> minRelationships;
  final int? minAnyProfessorRelationship;
  final int? minAnyFriendRelationship;
  final int? minTotalPositiveRelationships;
  final int? minCompletedEvents;
  final int? minReportCards;
  final List<String> requiredFlags;
  final int minDaysSinceLastStep;

  static const Set<String> professorNpcIds = {
    'npc_leonhardt',
    'npc_seria',
    'npc_garen',
    'npc_isabel',
    'npc_dwornell',
    'npc_laila',
  };

  static const Set<String> friendNpcIds = {
    'npc_rival',
    'npc_elena',
    'npc_aiden',
    'npc_miria',
    'npc_kyle',
  };

  static const Map<String, String> _npcLabels = {
    'npc_rival': '라이벌 동기',
    'npc_elena': '엘레나',
    'npc_aiden': '에이든',
    'npc_miria': '미리아',
    'npc_kyle': '카일',
    'npc_leonhardt': '레온하르트 교수',
    'npc_seria': '세리아 교수',
    'npc_garen': '가렌 교관',
    'npc_isabel': '이사벨 교수',
    'npc_dwornell': '드워넬 교수',
    'npc_laila': '라일라 교수',
    'npc_aria': '아리아',
    'npc_librarian': '사서',
  };

  static const Map<String, String> _flagLabels = {
    'academy_problem_solved': '교내 문제 해결 경험 1회',
    'academy_experienced_failure': '수업·실습·시험 실패 경험 1회',
  };

  static String npcLabel(String id) => _npcLabels[id] ?? id;

  List<String> describeUnmet(Character character, String trackId) {
    final unmet = <String>[];
    if (minYear != null && character.academyYear < minYear!) {
      unmet.add('$minYear학년 이상');
    }
    for (final entry in minStats.entries) {
      final cur = character.stats.getValue(entry.key);
      if (cur + 1e-9 < entry.value) {
        unmet.add(
          '${entry.key.shortLabel} ${cur.toStringAsFixed(0)}/${entry.value.toStringAsFixed(0)}',
        );
      }
    }
    if (minSocialStatus != null && character.socialStatus < minSocialStatus!) {
      unmet.add('지위 ${character.socialStatus}/$minSocialStatus');
    }
    if (minGold != null && character.gold < minGold!) {
      unmet.add('골드 ${character.gold}/${minGold}G');
    }
    for (final entry in minRelationships.entries) {
      final cur = character.relationships[entry.key] ?? 0;
      if (cur < entry.value) {
        unmet.add('${npcLabel(entry.key)} 호감도 $cur/${entry.value}');
      }
    }
    if (minAnyProfessorRelationship != null) {
      var best = 0;
      for (final id in professorNpcIds) {
        final v = character.relationships[id] ?? 0;
        if (v > best) best = v;
      }
      if (best < minAnyProfessorRelationship!) {
        unmet.add('교수 호감도 $best/$minAnyProfessorRelationship');
      }
    }
    if (minAnyFriendRelationship != null) {
      var best = 0;
      for (final id in friendNpcIds) {
        final v = character.relationships[id] ?? 0;
        if (v > best) best = v;
      }
      if (best < minAnyFriendRelationship!) {
        unmet.add('동기 호감도 $best/$minAnyFriendRelationship');
      }
    }
    if (minTotalPositiveRelationships != null) {
      final count = character.relationships.values.where((v) => v > 0).length;
      if (count < minTotalPositiveRelationships!) {
        unmet.add('친한 인물 $count/$minTotalPositiveRelationships명');
      }
    }
    if (minCompletedEvents != null) {
      final completed = character.eventStates
          .where((s) => s.status == EventStatus.completed)
          .length;
      if (completed < minCompletedEvents!) {
        unmet.add('사건 해결 $completed/$minCompletedEvents회');
      }
    }
    if (minReportCards != null) {
      final count = character.reportCards.length;
      if (count < minReportCards!) {
        unmet.add('학기 성적표 $count/$minReportCards회');
      }
    }
    for (final flag in requiredFlags) {
      if (!character.flags.contains(flag)) {
        unmet.add(_flagLabels[flag] ?? '선행 사건 완료 필요');
      }
    }
    final lastDay = character.academyStoryLastDay[trackId];
    if (lastDay != null) {
      final elapsed = character.totalDaysElapsed - lastDay;
      if (elapsed < minDaysSinceLastStep) {
        unmet.add('${minDaysSinceLastStep - elapsed}일 후 해금');
      }
    }
    return unmet;
  }

  bool isMet(Character character, String trackId) =>
      describeUnmet(character, trackId).isEmpty;
}

/// 아카데미 스토리 단일 선택지 (옵션 판정 실패 시 다음 단계로 못 넘어가고 재도전 대기).
class AcademyStoryChoice {
  const AcademyStoryChoice({
    required this.id,
    required this.label,
    required this.resultText,
    this.statDeltas = const {},
    this.goldDelta = 0,
    this.socialDelta = 0,
    this.passionDelta = 0,
    this.relationshipTarget,
    this.relationshipDelta = 0,
    this.codexId,
    this.codexCategory,
    this.checkStat,
    this.checkThreshold,
    this.failureText,
  });

  final String id;
  final String label;
  final String resultText;
  final Map<StatType, double> statDeltas;
  final int goldDelta;
  final int socialDelta;
  final int passionDelta;
  final String? relationshipTarget;
  final int relationshipDelta;
  final String? codexId;
  final String? codexCategory;
  final StatType? checkStat;
  final double? checkThreshold;
  final String? failureText;
}

/// 아카데미 소규모 장기 스토리 단계(챕터) 정의.
class AcademyStoryStage {
  const AcademyStoryStage({
    required this.title,
    required this.description,
    required this.choices,
    required this.condition,
    this.durationDays = 4,
    this.passionCost = GameConfig.passionCostPerAcademyStory,
  });

  final String title;
  final String description;
  final List<AcademyStoryChoice> choices;
  final AcademyStageCondition condition;
  final int durationDays;
  final int passionCost;
}

/// 병렬(중복) 진행 가능한 아카데미 장기 스토리 트랙.
///
/// - 일반/칭호 트랙은 최소 4~5개 단계(챕터)를 모두 통과해야만 [grantTitleId]를 지급한다.
/// - 방학 전용 트랙은 [grantTitleId]가 null이며, 능력치·인맥·열정·자금 보상을 제공한다.
class AcademyStoryTrack {
  const AcademyStoryTrack({
    required this.id,
    required this.title,
    required this.category,
    this.grantTitleId,
    this.grantTitleName,
    required this.effectSummary,
    required this.stages,
    this.onlyOnBreak = false,
    this.preferredClassId,
  });

  final String id;
  final String title;
  final AcademyStoryCategory category;
  final String? grantTitleId;
  final String? grantTitleName;
  final String effectSummary;
  final List<AcademyStoryStage> stages;
  final bool onlyOnBreak;
  final String? preferredClassId;
}

/// 졸업 칭호 메타 정보.
class AcademyTitleInfo {
  const AcademyTitleInfo({
    required this.id,
    required this.name,
    required this.category,
    required this.effectSummary,
  });

  final String id;
  final String name;
  final AcademyStoryCategory category;
  final String effectSummary;
}

/// 졸업식 미니 엔딩 평가 결과.
class GraduationEvaluation {
  const GraduationEvaluation({
    required this.academicRank,
    required this.averageScore,
    required this.titles,
    required this.valedictorianBonusGold,
    required this.valedictorianBonusSocial,
    required this.farewellText,
  });

  final String academicRank;
  final double averageScore;
  final List<AcademyTitleInfo> titles;
  final int valedictorianBonusGold;
  final int valedictorianBonusSocial;
  final String farewellText;
}

/// 아카데미 장기 스토리(4~5단계 챕터형·다중 해금 조건·중복 진행)와 졸업 칭호를 관리하는 서비스.
class AcademyStoryService {
  const AcademyStoryService();

  static const Map<String, AcademyTitleInfo> titleCatalog = {
    'title_valedictorian': AcademyTitleInfo(
      id: 'title_valedictorian',
      name: '수석 졸업생',
      category: AcademyStoryCategory.academic,
      effectSummary: '지식 판정 +6% · 왕실 추천 · 졸업 지원금 +50G',
    ),
    'title_salutatorian': AcademyTitleInfo(
      id: 'title_salutatorian',
      name: '차석 졸업생',
      category: AcademyStoryCategory.academic,
      effectSummary: '지식 판정 +6% · 교수 추천서 · 졸업 지원금 +25G',
    ),
    'title_favorite_disciple': AcademyTitleInfo(
      id: 'title_favorite_disciple',
      name: '교수의 수제자',
      category: AcademyStoryCategory.academic,
      effectSummary: '전공 연구 이벤트 지원 · 지혜 판정 우대',
    ),
    'title_promising_warrior': AcademyTitleInfo(
      id: 'title_promising_warrior',
      name: '유망한 전사',
      category: AcademyStoryCategory.major,
      effectSummary: '전투 공/방 보너스 · 힘/체력 판정 +6%',
    ),
    'title_promising_mage': AcademyTitleInfo(
      id: 'title_promising_mage',
      name: '유망한 마법사',
      category: AcademyStoryCategory.major,
      effectSummary: '전투 공/방 보너스 · 지능 판정 +6%',
    ),
    'title_promising_engineer': AcademyTitleInfo(
      id: 'title_promising_engineer',
      name: '유망한 공학자',
      category: AcademyStoryCategory.major,
      effectSummary: '전투 공/방 보너스 · 민첩/지능 판정 +6%',
    ),
    'title_promising_cleric': AcademyTitleInfo(
      id: 'title_promising_cleric',
      name: '유망한 성직자',
      category: AcademyStoryCategory.major,
      effectSummary: '전투 공/방 보너스 · 정신력 판정 +6%',
    ),
    'title_promising_explorer': AcademyTitleInfo(
      id: 'title_promising_explorer',
      name: '유망한 탐험가',
      category: AcademyStoryCategory.major,
      effectSummary: '전투 방어 보너스 · 유적/탐험 단서 우대',
    ),
    'title_social_darling': AcademyTitleInfo(
      id: 'title_social_darling',
      name: '사교계의 총아',
      category: AcademyStoryCategory.social,
      effectSummary: '사기·소매치기 75% 확률 간파 및 역보상!',
    ),
    'title_popular_student': AcademyTitleInfo(
      id: 'title_popular_student',
      name: '아카데미의 인기인',
      category: AcademyStoryCategory.social,
      effectSummary: '모든 인물 호감도 상승량 +1 보너스',
    ),
    'title_trusted_mediator': AcademyTitleInfo(
      id: 'title_trusted_mediator',
      name: '신뢰받는 중재자',
      category: AcademyStoryCategory.social,
      effectSummary: '지혜·협상 판정 +5%',
    ),
    'title_noble_patron': AcademyTitleInfo(
      id: 'title_noble_patron',
      name: '명문가의 인연',
      category: AcademyStoryCategory.social,
      effectSummary: '귀족 이벤트 우대 · 지위 상승',
    ),
    'title_model_student': AcademyTitleInfo(
      id: 'title_model_student',
      name: '모범 졸업생',
      category: AcademyStoryCategory.character,
      effectSummary: '교수 신뢰 · 공공기관 추천 플래그 부여',
    ),
    'title_problem_solver': AcademyTitleInfo(
      id: 'title_problem_solver',
      name: '아카데미의 해결사',
      category: AcademyStoryCategory.character,
      effectSummary: '길드 의뢰 신뢰 · 조사 이벤트 우대',
    ),
    'title_eternal_companion': AcademyTitleInfo(
      id: 'title_eternal_companion',
      name: '영원한 동료',
      category: AcademyStoryCategory.character,
      effectSummary: '동기와의 유대 지속 · 후속 재회 우대',
    ),
    'title_indomitable_will': AcademyTitleInfo(
      id: 'title_indomitable_will',
      name: '불굴의 의지',
      category: AcademyStoryCategory.character,
      effectSummary: '좌절 극복 경험 · 정신력 보너스',
    ),
    'title_forbidden_reader': AcademyTitleInfo(
      id: 'title_forbidden_reader',
      name: '금서의 열람자',
      category: AcademyStoryCategory.secret,
      effectSummary: '고대 지식 및 역사 도감 단서 해금',
    ),
    'title_night_patroller': AcademyTitleInfo(
      id: 'title_night_patroller',
      name: '밤의 순찰자',
      category: AcademyStoryCategory.secret,
      effectSummary: '민첩·잠입 판정 +6%',
    ),
    'title_forgotten_heir': AcademyTitleInfo(
      id: 'title_forgotten_heir',
      name: '잊힌 연구의 계승자',
      category: AcademyStoryCategory.secret,
      effectSummary: '마왕 관련 초기 단서 계승',
    ),
    'title_student_council': AcademyTitleInfo(
      id: 'title_student_council',
      name: '학생회의 중심',
      category: AcademyStoryCategory.special,
      effectSummary: '정치·행정 평판 상승',
    ),
    'title_festival_star': AcademyTitleInfo(
      id: 'title_festival_star',
      name: '축제의 주인공',
      category: AcademyStoryCategory.special,
      effectSummary: '대중 평판 · 사교 열정 관리 우대',
    ),
    'title_hidden_hero': AcademyTitleInfo(
      id: 'title_hidden_hero',
      name: '아카데미의 숨겨진 영웅',
      category: AcademyStoryCategory.special,
      effectSummary: '왕실 신뢰 · 고대 유적 단서 획득',
    ),
  };

  /// 4단계 학업·인성·비밀·특별 트랙을 빠르게 구성하는 헬퍼.
  static List<AcademyStoryStage> _buildFourStageArc({
    required String s1Title,
    required String s1Desc,
    required String s1ChoiceA,
    required String s1ResA,
    required String s1ChoiceB,
    required String s1ResB,
    required AcademyStageCondition c1,
    required String s2Title,
    required String s2Desc,
    required String s2ChoiceA,
    required String s2ResA,
    required AcademyStageCondition c2,
    required String s3Title,
    required String s3Desc,
    required String s3ChoiceA,
    required String s3ResA,
    required String s3ChoiceB,
    required String s3ResB,
    required AcademyStageCondition c3,
    required String s4Title,
    required String s4Desc,
    required String s4ChoiceA,
    required String s4ResA,
    required AcademyStageCondition c4,
    required StatType primaryStat,
    StatType secondaryStat = StatType.wisdom,
    String? npcId,
    String? codexId,
    String? codexCategory,
    double finalThreshold = 15,
  }) {
    return [
      AcademyStoryStage(
        title: s1Title,
        description: s1Desc,
        condition: c1,
        durationDays: 3,
        passionCost: 5,
        choices: [
          AcademyStoryChoice(
            id: 's1_a',
            label: s1ChoiceA,
            resultText: s1ResA,
            statDeltas: {primaryStat: 0.5},
            relationshipTarget: npcId,
            relationshipDelta: npcId == null ? 0 : 2,
            codexId: codexId,
            codexCategory: codexCategory,
          ),
          AcademyStoryChoice(
            id: 's1_b',
            label: s1ChoiceB,
            resultText: s1ResB,
            statDeltas: {secondaryStat: 0.4},
            passionDelta: 2,
            socialDelta: 1,
          ),
        ],
      ),
      AcademyStoryStage(
        title: s2Title,
        description: s2Desc,
        condition: c2,
        durationDays: 4,
        passionCost: 6,
        choices: [
          AcademyStoryChoice(
            id: 's2_a',
            label: s2ChoiceA,
            resultText: s2ResA,
            statDeltas: {primaryStat: 0.7, secondaryStat: 0.3},
            relationshipTarget: npcId,
            relationshipDelta: npcId == null ? 0 : 2,
            checkStat: primaryStat,
            checkThreshold: (finalThreshold - 3).clamp(10, 22),
            failureText: '준비가 부족해 아쉬운 결과를 남겼다. 실력을 더 키워 다시 도전해야 한다.',
          ),
        ],
      ),
      AcademyStoryStage(
        title: s3Title,
        description: s3Desc,
        condition: c3,
        durationDays: 4,
        passionCost: 7,
        choices: [
          AcademyStoryChoice(
            id: 's3_a',
            label: s3ChoiceA,
            resultText: s3ResA,
            statDeltas: {primaryStat: 0.8},
            socialDelta: 1,
            relationshipTarget: npcId,
            relationshipDelta: npcId == null ? 0 : 2,
          ),
          AcademyStoryChoice(
            id: 's3_b',
            label: s3ChoiceB,
            resultText: s3ResB,
            statDeltas: {secondaryStat: 0.7},
            goldDelta: 18,
            socialDelta: 1,
          ),
        ],
      ),
      AcademyStoryStage(
        title: s4Title,
        description: s4Desc,
        condition: c4,
        durationDays: 4,
        passionCost: 8,
        choices: [
          AcademyStoryChoice(
            id: 's4_final',
            label: s4ChoiceA,
            resultText: s4ResA,
            statDeltas: {primaryStat: 1.0, secondaryStat: 0.6},
            socialDelta: 2,
            goldDelta: 25,
            checkStat: primaryStat,
            checkThreshold: finalThreshold,
            failureText: '마지막 관문에서 한 걸음 부족했다! 열정과 능력치를 더 끌어올린 뒤 재도전하자.',
          ),
        ],
      ),
    ];
  }

  /// 5단계 전공·사교 트랙을 구성하는 헬퍼.
  static List<AcademyStoryStage> _buildFiveStageArc({
    required String s1Title,
    required String s1Desc,
    required String s2Title,
    required String s2Desc,
    required String s3Title,
    required String s3Desc,
    required String s4Title,
    required String s4Desc,
    required String s5Title,
    required String s5Desc,
    required StatType primaryStat,
    required StatType secondaryStat,
    required String npcId,
    String? codexId,
    String? codexCategory,
    int s3Gold = 0,
    int s4Status = 2,
    int s5Status = 3,
    double finalThreshold = 16,
    AcademyStageCondition? s1Condition,
  }) {
    return [
      AcademyStoryStage(
        title: s1Title,
        description: s1Desc,
        condition: s1Condition ??
            AcademyStageCondition(
              minStats: {primaryStat: 12},
              minRelationships: {npcId: 2},
              minDaysSinceLastStep: 0,
            ),
        durationDays: 3,
        passionCost: 5,
        choices: [
          AcademyStoryChoice(
            id: 'p1_go',
            label: '적극적으로 나서서 첫 경험을 쌓는다',
            resultText: '첫 발을 성공적으로 내디뎌 주목을 받았다!',
            statDeltas: {primaryStat: 0.5},
            relationshipTarget: npcId,
            relationshipDelta: 2,
            codexId: codexId,
            codexCategory: codexCategory,
          ),
        ],
      ),
      AcademyStoryStage(
        title: s2Title,
        description: s2Desc,
        condition: AcademyStageCondition(
          minStats: {primaryStat: 12},
          minRelationships: {npcId: 1},
          minDaysSinceLastStep: 45,
        ),
        durationDays: 4,
        passionCost: 6,
        choices: [
          AcademyStoryChoice(
            id: 'p2_go',
            label: '선배·동료들과 합류해 실력을 다진다',
            resultText: '기초가 한층 단단해졌고 더 큰 무대의 초대장이 눈에 들어왔다.',
            statDeltas: {primaryStat: 0.6, secondaryStat: 0.3},
            relationshipTarget: npcId,
            relationshipDelta: 2,
          ),
        ],
      ),
      AcademyStoryStage(
        title: s3Title,
        description: s3Desc,
        condition: AcademyStageCondition(
          minYear: 2,
          minStats: {primaryStat: 13, secondaryStat: 11},
          minGold: s3Gold > 0 ? s3Gold : null,
          minDaysSinceLastStep: 60,
        ),
        durationDays: 4,
        passionCost: 7,
        choices: [
          AcademyStoryChoice(
            id: 'p3_go',
            label: '위험을 무릅쓰고 정면으로 부딪힌다',
            resultText: '어려운 난관을 넘어서며 아카데미 내에서 이름이 알려졌다!',
            statDeltas: {primaryStat: 0.8},
            socialDelta: 1,
            checkStat: primaryStat,
            checkThreshold: (finalThreshold - 3).clamp(11, 22),
            failureText: '예상보다 벽이 높았다. 조금 더 단련하고 다시 도전해야 한다.',
          ),
        ],
      ),
      AcademyStoryStage(
        title: s4Title,
        description: s4Desc,
        condition: AcademyStageCondition(
          minYear: 2,
          minStats: {primaryStat: 14},
          minSocialStatus: s4Status,
          minRelationships: {npcId: 3},
          minDaysSinceLastStep: 60,
        ),
        durationDays: 4,
        passionCost: 7,
        choices: [
          AcademyStoryChoice(
            id: 'p4_go',
            label: '정정당당하게 실력과 품격을 증명한다',
            resultText: '모두가 숨을 죽이고 지켜본 끝에 훌륭한 평가를 받아냈다!',
            statDeltas: {primaryStat: 0.7, secondaryStat: 0.5},
            socialDelta: 1,
            relationshipTarget: npcId,
            relationshipDelta: 2,
          ),
        ],
      ),
      AcademyStoryStage(
        title: s5Title,
        description: s5Desc,
        condition: AcademyStageCondition(
          minYear: 3,
          minStats: {primaryStat: 16, secondaryStat: 13},
          minSocialStatus: s5Status,
          minRelationships: {npcId: 4},
          minDaysSinceLastStep: 75,
        ),
        durationDays: 4,
        passionCost: 8,
        choices: [
          AcademyStoryChoice(
            id: 'p5_final',
            label: '졸업 전 최종 시험에 모든 것을 건다',
            resultText: '오랜 시간 쌓아 온 모든 노력이 결실을 맺어 영예로운 칭호를 거머쥐었다!',
            statDeltas: {primaryStat: 1.0, secondaryStat: 0.6},
            socialDelta: 2,
            goldDelta: 30,
            checkStat: primaryStat,
            checkThreshold: finalThreshold,
            failureText: '아깝게 최종 문턱에서 미끄러졌다! 능력치를 더 다듬어 졸업 전에 다시 도전하자.',
          ),
        ],
      ),
    ];
  }

  static final List<AcademyStoryTrack> tracks = [
    // --- 학업 (4단계) ---
    AcademyStoryTrack(
      id: 'story_valedictorian',
      title: '아카데미의 정점 — 수석 졸업생',
      category: AcademyStoryCategory.academic,
      grantTitleId: 'title_valedictorian',
      grantTitleName: '수석 졸업생',
      effectSummary: '지식 판정 +6% · 왕실 추천 · 졸업 지원금 +50G',
      stages: _buildFourStageArc(
        s1Title: '1단계: 성적표와 라이벌',
        s1Desc: '첫 성적표를 받아 든 당신에게 성적 최상위권 동기가 경쟁을 제안했다. "졸업까지 그 자리를 지킬 수 있을까?"',
        s1ChoiceA: '정정당당히 경쟁을 받아들인다',
        s1ResA: '뜨거운 경쟁심이 솟아올랐다. 이제 시작일 뿐이다.',
        s1ChoiceB: '미소 지으며 서로 성장하자고 답한다',
        s1ResB: '품격 있는 대답으로 동기들의 호감을 샀다.',
        c1: const AcademyStageCondition(
          minStats: {StatType.intelligence: 11},
          minReportCards: 1,
          minDaysSinceLastStep: 0,
        ),
        s2Title: '2단계: 교수의 특별 과제',
        s2Desc: '우수 생도들을 대상으로 고대 문헌 해석과 마법 이론 증명을 겸한 특별 과제가 주어졌다.',
        s2ChoiceA: '밤낮으로 문헌과 이론을 분석해 제출한다',
        s2ResA: '까다로운 증명까지 완벽히 해내 교수진의 주목을 받았다!',
        c2: const AcademyStageCondition(
          minStats: {StatType.intelligence: 13, StatType.wisdom: 11},
          minDaysSinceLastStep: 60,
        ),
        s3Title: '3단계: 경쟁자의 위기',
        s3Desc: '집안 사정이 급격히 기울어 학업을 포기하려는 라이벌을 목격했다. 어떻게 할까?',
        s3ChoiceA: '기꺼이 노트와 학습을 나누며 라이벌을 돕는다',
        s3ResA: '덕분에 라이벌도 다시 일어섰고 학교 전체에 선한 명성이 퍼졌다.',
        s3ChoiceB: '동정은 잠시 접고 내 연구에 집중한다',
        s3ResB: '냉정하지만 확실하게 선두 자리를 굳혔다.',
        c3: const AcademyStageCondition(
          minYear: 2,
          minStats: {StatType.intelligence: 14},
          minRelationships: {'npc_rival': 2},
          minDaysSinceLastStep: 75,
        ),
        s4Title: '4단계: 졸업 논문 최종 심사',
        s4Desc: '아카데미 최고의 명예가 걸린 졸업 논문 발표일. 교수진의 날카로운 질문이 쏟아진다!',
        s4ChoiceA: '완벽한 논리로 논문을 발표해 심사를 돌파한다',
        s4ResA: '전원 일치의 찬사 속에 마침내 [수석 졸업생]의 영예를 손에 넣었다!',
        c4: const AcademyStageCondition(
          minYear: 3,
          minStats: {StatType.intelligence: 16, StatType.wisdom: 13},
          minSocialStatus: 2,
          minDaysSinceLastStep: 75,
        ),
        primaryStat: StatType.intelligence,
        secondaryStat: StatType.wisdom,
        npcId: 'npc_rival',
        finalThreshold: 16,
      ),
    ),
    AcademyStoryTrack(
      id: 'story_disciple',
      title: '교수의 총애 — 특별한 제자',
      category: AcademyStoryCategory.academic,
      grantTitleId: 'title_favorite_disciple',
      grantTitleName: '교수의 수제자',
      effectSummary: '전공 연구 지원 · 지혜 우대',
      stages: _buildFourStageArc(
        s1Title: '1단계: 수업 후 개인 질문',
        s1Desc: '레온하르트 교수에게 천공의 낙성에 관한 날카로운 질문을 던졌다.',
        s1ChoiceA: '논리적인 근거를 들어 더 깊이 질문한다',
        s1ResA: '교수가 흥미로운 눈빛으로 다음번 연구실 방문을 허락했다.',
        s1ChoiceB: '예의 바르게 참고 문헌을 여쭤본다',
        s1ResB: '성실한 태도에 좋은 인상을 남겼다.',
        c1: const AcademyStageCondition(
          minStats: {StatType.wisdom: 11},
          minRelationships: {'npc_leonhardt': 4},
          minDaysSinceLastStep: 0,
        ),
        s2Title: '2단계: 연구실 문헌 정리',
        s2Desc: '수백 권의 오래된 연대기와 지도 조각을 분류하는 고된 작업이 맡겨졌다.',
        s2ChoiceA: '연대별로 완벽하게 정리하며 기록을 분석한다',
        s2ResA: '교수가 감탄하며 비밀 연구 노트의 일부를 보여 주었다!',
        c2: const AcademyStageCondition(
          minStats: {StatType.wisdom: 12, StatType.intelligence: 11},
          minRelationships: {'npc_leonhardt': 1},
          minDaysSinceLastStep: 50,
        ),
        s3Title: '3단계: 유물 감정과 외부 조사',
        s3Desc: '교수의 연구에 필요한 고대 파편을 감정하고 단서를 확보해야 한다.',
        s3ChoiceA: '정밀한 분석으로 가짜와 진품을 가려낸다',
        s3ResA: '교수의 연구가 크게 진전되며 깊은 신뢰를 얻었다.',
        s3ChoiceB: '수수료를 받고 상인에게 정보를 되판다',
        s3ResB: '약간의 골드를 챙겼지만 학자적 양심이 찔렸다.',
        c3: const AcademyStageCondition(
          minYear: 2,
          minStats: {StatType.intelligence: 13},
          minRelationships: {'npc_leonhardt': 3},
          minGold: 25,
          minDaysSinceLastStep: 65,
        ),
        s4Title: '4단계: 졸업 추천서 수여',
        s4Desc: '수제자에게만 허락되는 레온하르트 교수의 친필 추천서 심사다.',
        s4ChoiceA: '공동 연구 보고서를 제출해 인정을 받는다',
        s4ResA: '교수가 흐뭇하게 웃으며 [교수의 수제자] 추천서를 건넸다!',
        c4: const AcademyStageCondition(
          minYear: 3,
          minStats: {StatType.wisdom: 15, StatType.intelligence: 14},
          minRelationships: {'npc_leonhardt': 4},
          minDaysSinceLastStep: 75,
        ),
        primaryStat: StatType.wisdom,
        secondaryStat: StatType.intelligence,
        npcId: 'npc_leonhardt',
        codexId: 'npc_leonhardt',
        codexCategory: 'character',
        finalThreshold: 15,
      ),
    ),
    // --- 전공 (5단계) ---
    AcademyStoryTrack(
      id: 'story_promising_warrior',
      title: '검의 재능 — 유망한 전사',
      category: AcademyStoryCategory.major,
      grantTitleId: 'title_promising_warrior',
      grantTitleName: '유망한 전사',
      effectSummary: '전투 공/방 보너스 · 힘/체력 판정 +6%',
      preferredClassId: 'warrior',
      stages: _buildFiveStageArc(
        s1Title: '1단계: 첫 번째 대련',
        s1Desc: '검술 실습장에서 동기생과의 첫 실전 모의 대련이 열렸다.',
        s2Title: '2단계: 검술부 정식 입단',
        s2Desc: '가렌 교관과 선배들의 혹독한 입단 훈련이 시작되었다.',
        s3Title: '3단계: 외곽 토벌 실습',
        s3Desc: '아카데미 외곽 숲에 나타난 사나운 마물을 동료들과 토벌해야 한다.',
        s4Title: '4단계: 교내 검술 대회',
        s4Desc: '부상을 입은 라이벌과 정정당당하게 승부를 겨룰 결승 무대다.',
        s5Title: '5단계: 교관과의 졸업 대련',
        s5Desc: '전직 왕국 기사단장 가렌 교관과의 마지막 진검 모의 대련이다!',
        primaryStat: StatType.strength,
        secondaryStat: StatType.vitality,
        npcId: 'npc_garen',
        codexId: 'npc_garen',
        codexCategory: 'character',
        s4Status: 1,
        s5Status: 2,
      ),
    ),
    AcademyStoryTrack(
      id: 'story_promising_mage',
      title: '마력의 재능 — 유망한 마법사',
      category: AcademyStoryCategory.major,
      grantTitleId: 'title_promising_mage',
      grantTitleName: '유망한 마법사',
      effectSummary: '전투 공/방 보너스 · 지능 판정 +6%',
      preferredClassId: 'mage',
      stages: _buildFiveStageArc(
        s1Title: '1단계: 특이한 마력 반응',
        s1Desc: '기초 마법 실습 중 수정구가 유난히 밝게 공명하며 세리아 교수의 시선을 끌었다.',
        s2Title: '2단계: 마법 연구부 합류',
        s2Desc: '선배들의 술식 연구에 참여하며 본격적인 마법 제어에 도전한다.',
        s3Title: '3단계: 고유 술식 개발 과제',
        s3Desc: '기존 주문을 변형해 자신만의 소형 술식을 완성해야 한다.',
        s4Title: '4단계: 실습실 마력 폭주 수습',
        s4Desc: '동기생의 실험이 폭주했다! 침착하게 술식 구조를 해체해야 한다.',
        s5Title: '5단계: 졸업 마법 시연회',
        s5Desc: '전교생과 교수진 앞에서 완성된 고유 마법을 선보인다!',
        primaryStat: StatType.intelligence,
        secondaryStat: StatType.dexterity,
        npcId: 'npc_seria',
        codexId: 'npc_seria',
        codexCategory: 'character',
        s4Status: 1,
        s5Status: 2,
      ),
    ),
    AcademyStoryTrack(
      id: 'story_promising_engineer',
      title: '기계와 연금술 — 유망한 공학자',
      category: AcademyStoryCategory.major,
      grantTitleId: 'title_promising_engineer',
      grantTitleName: '유망한 공학자',
      effectSummary: '전투 공/방 보너스 · 민첩/지능 판정 +6%',
      preferredClassId: 'engineer',
      stages: _buildFiveStageArc(
        s1Title: '1단계: 고장 난 마력 장치 수리',
        s1Desc: '연습용 마도 램프가 멈춰 섰다. 드워넬 교수가 당신의 손재주를 시험한다.',
        s2Title: '2단계: 공학부 동아리 가입',
        s2Desc: '기름 냄새가 가득한 공방에서 밤낮없이 태엽과 회로를 다룬다.',
        s3Title: '3단계: 공동 발명품 제작',
        s3Desc: '재료비를 모아 동료들과 실용적인 마도 도구를 제작한다.',
        s4Title: '4단계: 폭주한 자동 골렘 개량',
        s4Desc: '설계 결함으로 폭주한 전시용 골렘의 코어를 분석하고 수리한다.',
        s5Title: '5단계: 졸업 발명품 전시회',
        s5Desc: '왕국 장인들까지 참관하는 최종 전시회에서 독자 장치를 시연한다!',
        primaryStat: StatType.dexterity,
        secondaryStat: StatType.intelligence,
        npcId: 'npc_dwornell',
        codexId: 'npc_dwornell',
        codexCategory: 'character',
        s3Gold: 25,
        s4Status: 1,
        s5Status: 2,
      ),
    ),
    AcademyStoryTrack(
      id: 'story_promising_cleric',
      title: '신앙의 길 — 유망한 성직자',
      category: AcademyStoryCategory.major,
      grantTitleId: 'title_promising_cleric',
      grantTitleName: '유망한 성직자',
      effectSummary: '전투 공/방 보너스 · 정신력 판정 +6%',
      preferredClassId: 'cleric',
      stages: _buildFiveStageArc(
        s1Title: '1단계: 신학 수업의 질문',
        s1Desc: '이사벨 교수가 던진 고대 신앙에 관한 깊은 물음에 답해야 한다.',
        s2Title: '2단계: 주말 신전 봉사',
        s2Desc: '예배당과 대성당 치유소에서 지친 이들을 정성껏 보살핀다.',
        s3Title: '3단계: 부상 생도 치유 보조',
        s3Desc: '모의전 도중 크게 다친 생도의 응급 치유를 돕는다.',
        s4Title: '4단계: 빛을 잃은 성물 조사',
        s4Desc: '성물에 남은 기이한 검은 흔적을 조사하고 정화 기도를 올린다.',
        s5Title: '5단계: 성직자 임명 심사',
        s5Desc: '대성당 사제단 앞에서 흔들림 없는 신앙과 정신력을 증명한다!',
        primaryStat: StatType.wisdom,
        secondaryStat: StatType.vitality,
        npcId: 'npc_isabel',
        codexId: 'npc_isabel',
        codexCategory: 'character',
        s4Status: 1,
        s5Status: 2,
      ),
    ),
    AcademyStoryTrack(
      id: 'story_promising_explorer',
      title: '미지의 세계 — 유망한 탐험가',
      category: AcademyStoryCategory.major,
      grantTitleId: 'title_promising_explorer',
      grantTitleName: '유망한 탐험가',
      effectSummary: '전투 방어 보너스 · 유적/탐험 단서 우대',
      stages: _buildFiveStageArc(
        s1Title: '1단계: 지도에 없는 골목',
        s1Desc: '라일라 교수의 과제 중 옛 지도에도 표시되지 않은 석조 계단을 발견했다.',
        s2Title: '2단계: 탐험 동아리 합류',
        s2Desc: '캠퍼스 밖 지형을 측량하고 야영 생존 기술을 배운다.',
        s3Title: '3단계: 교외 소규모 원정',
        s3Desc: '비 오는 숲길 속에서 동료를 이끌고 무사히 귀환해야 한다.',
        s4Title: '4단계: 낡은 유적 유물 회수',
        s4Desc: '무너진 석실의 함정을 피해 오래된 유물 조각을 조사한다.',
        s5Title: '5단계: 최종 탐험 보고서 제출',
        s5Desc: '수년간 직접 발로 쓴 지도를 교수진 앞에서 검증받는다!',
        primaryStat: StatType.dexterity,
        secondaryStat: StatType.vitality,
        npcId: 'npc_laila',
        codexId: 'npc_laila',
        codexCategory: 'character',
        s4Status: 1,
        s5Status: 2,
      ),
    ),
    // --- 사교 (5단계) ---
    AcademyStoryTrack(
      id: 'story_social_darling',
      title: '사교계의 총아',
      category: AcademyStoryCategory.social,
      grantTitleId: 'title_social_darling',
      grantTitleName: '사교계의 총아',
      effectSummary: '졸업 후 사기·소매치기 75% 간파 및 역보상!',
      stages: _buildFiveStageArc(
        s1Title: '1단계: 첫 연회 초대장',
        s1Desc: '귀족 생도 카일이 작은 사교 모임의 초대장을 건넸다.',
        s2Title: '2단계: 소문과 평판 관리',
        s2Desc: '긍정과 부정이 섞인 소문 속에서 품격과 처세술을 발휘해야 한다.',
        s3Title: '3단계: 귀족 가문의 사적 만찬',
        s3Desc: '복잡한 이해관계가 얽힌 만찬 자리에서 예법과 화술을 시험받는다.',
        s4Title: '4단계: 왕립 대무도회',
        s4Desc: '아카데미 최대의 무도회에서 다양한 가문과 깊은 친분을 맺는다.',
        s5Title: '5단계: 졸업 사교회',
        s5Desc: '귀족과 평민을 아우르며 사교계의 정점에 설 마지막 기회다!',
        primaryStat: StatType.wisdom,
        secondaryStat: StatType.dexterity,
        npcId: 'npc_kyle',
        codexId: 'npc_kyle',
        codexCategory: 'character',
        s3Gold: 35,
        s4Status: 3,
        s5Status: 4,
        s1Condition: const AcademyStageCondition(
          minSocialStatus: 2,
          minRelationships: {'npc_kyle': 2},
          minDaysSinceLastStep: 0,
        ),
      ),
    ),
    AcademyStoryTrack(
      id: 'story_popular_student',
      title: '모두의 친구 — 인기인',
      category: AcademyStoryCategory.social,
      grantTitleId: 'title_popular_student',
      grantTitleName: '아카데미의 인기인',
      effectSummary: '모든 인물 호감도 상승량 +1 보너스',
      stages: _buildFiveStageArc(
        s1Title: '1단계: 학과를 넘은 점심',
        s1Desc: '미리아와 함께 여러 학과 생도들을 한 식탁으로 모았다.',
        s2Title: '2단계: 동기들의 고민 상담소',
        s2Desc: '지친 친구들의 이야기를 끝까지 들어주며 신뢰를 얻는다.',
        s3Title: '3단계: 작은 소모임 주최',
        s3Desc: '직접 기획한 야식 모임과 야외 소풍으로 큰 호응을 얻는다.',
        s4Title: '4단계: 갈라진 친구들 화해',
        s4Desc: '오해로 멀어진 동기들을 다시 한자리에 불러 화해시킨다.',
        s5Title: '5단계: 졸업식 감사 릴레이',
        s5Desc: '수많은 생도가 당신을 찾아와 감사 인사를 전하는 감동의 무대다!',
        primaryStat: StatType.wisdom,
        secondaryStat: StatType.vitality,
        npcId: 'npc_miria',
        codexId: 'npc_miria',
        codexCategory: 'character',
        s4Status: 2,
        s5Status: 3,
        s1Condition: const AcademyStageCondition(
          minAnyFriendRelationship: 2,
          minTotalPositiveRelationships: 2,
          minDaysSinceLastStep: 0,
        ),
      ),
    ),
    AcademyStoryTrack(
      id: 'story_mediator',
      title: '신뢰받는 중재자',
      category: AcademyStoryCategory.social,
      grantTitleId: 'title_trusted_mediator',
      grantTitleName: '신뢰받는 중재자',
      effectSummary: '지혜·협상 판정 +5%',
      stages: _buildFourStageArc(
        s1Title: '1단계: 귀족과 평민의 충돌',
        s1Desc: '연무장 순서를 두고 대치하는 양측의 목소리를 차분히 듣는다.',
        s1ChoiceA: '양쪽이 수긍할 공동 일정표를 제안한다',
        s1ResA: '신속한 조율에 모두가 고개를 끄덕였다.',
        s1ChoiceB: '규칙서를 펼쳐 공정한 기준을 짚어 준다',
        s1ResB: '명쾌한 해석으로 다툼을 가라앉혔다.',
        c1: const AcademyStageCondition(
          minStats: {StatType.wisdom: 12},
          minSocialStatus: 1,
          minAnyFriendRelationship: 2,
          minDaysSinceLastStep: 0,
        ),
        s2Title: '2단계: 동아리 간 예산 분쟁',
        s2Desc: '축제 지원금을 두고 검술부와 마법부가 팽팽히 맞섰다.',
        s2ChoiceA: '공동 행사를 제안해 예산을 효율적으로 나눈다',
        s2ResA: '두 동아리 모두 만족하며 당신의 조율력을 인정했다!',
        c2: const AcademyStageCondition(
          minStats: {StatType.wisdom: 12},
          minSocialStatus: 1,
          minDaysSinceLastStep: 50,
        ),
        s3Title: '3단계: 시험 결과 항의 조정',
        s3Desc: '채점 기준에 불만을 품은 생도들과 교수진 사이를 중재한다.',
        s3ChoiceA: '객관적인 재검토 절차를 이끌어낸다',
        s3ResA: '양측의 체면을 모두 지키며 원만하게 마무리했다.',
        s3ChoiceB: '학생들의 의견을 정리해 정중히 건의서를 올린다',
        s3ResB: '질서 있는 태도에 교수진이 신뢰를 보냈다.',
        c3: const AcademyStageCondition(
          minYear: 2,
          minStats: {StatType.wisdom: 13},
          minSocialStatus: 2,
          minDaysSinceLastStep: 65,
        ),
        s4Title: '4단계: 전교 화합 선언',
        s4Desc: '큰 갈등을 넘어 졸업 전 마지막 화합 협의회를 주재한다!',
        s4ChoiceA: '모두의 합의를 끌어내 [신뢰받는 중재자]로 인정받는다',
        s4ResA: '길드와 조직에서도 눈독 들이는 명협상가가 되었다!',
        c4: const AcademyStageCondition(
          minYear: 3,
          minStats: {StatType.wisdom: 15},
          minSocialStatus: 3,
          minDaysSinceLastStep: 75,
        ),
        primaryStat: StatType.wisdom,
        finalThreshold: 15,
      ),
    ),
    AcademyStoryTrack(
      id: 'story_noble_patron',
      title: '명문가의 인연',
      category: AcademyStoryCategory.social,
      grantTitleId: 'title_noble_patron',
      grantTitleName: '명문가의 인연',
      effectSummary: '귀족 이벤트 우대 · 지위 상승',
      stages: _buildFourStageArc(
        s1Title: '1단계: 명문가 생도와의 만남',
        s1Desc: '유력 가문의 후계자인 카일이 당신의 실력을 유심히 살핀다.',
        s1ChoiceA: '예의를 갖추고 가문의 역사에 대해 대화한다',
        s1ResA: '생각보다 깊은 소양에 카일이 호감을 보였다.',
        s1ChoiceB: '솔직한 포부를 밝혀 깊은 인상을 남긴다',
        s1ResB: '당당한 태도에 가문 연회 소식을 귀띔해 주었다.',
        c1: const AcademyStageCondition(
          minSocialStatus: 3,
          minRelationships: {'npc_kyle': 2},
          minDaysSinceLastStep: 0,
        ),
        s2Title: '2단계: 가문 심부름과 시험',
        s2Desc: '가문에서 보낸 까다로운 서신과 예법 시험을 무사히 넘겨야 한다.',
        s2ChoiceA: '한 치의 실수 없이 완벽하게 처리한다',
        s2ResA: '가문 집사가 감탄하며 후한 사례를 전했다.',
        c2: const AcademyStageCondition(
          minYear: 2,
          minSocialStatus: 2,
          minRelationships: {'npc_kyle': 2},
          minDaysSinceLastStep: 60,
        ),
        s3Title: '3단계: 본가 만찬 초대',
        s3Desc: '수도 귀족 지구의 웅장한 저택 만찬에 정식 손님으로 초대되었다.',
        s3ChoiceA: '당주 앞에서 품위 있는 태도로 대화를 나눈다',
        s3ResA: '유력 가문이 당신을 주목할 인재로 기록해 두었다.',
        s3ChoiceB: '선물로 가져온 귀한 차를 정중히 올린다',
        s3ResB: '섬세한 배려가 크게 호평을 받았다.',
        c3: const AcademyStageCondition(
          minYear: 2,
          minSocialStatus: 3,
          minGold: 40,
          minRelationships: {'npc_kyle': 3},
          minDaysSinceLastStep: 75,
        ),
        s4Title: '4단계: 가문의 추천장 수여',
        s4Desc: '졸업을 앞두고 명문가의 정식 후원 인장을 받을 마지막 면담이다.',
        s4ChoiceA: '명예로운 인연을 약속하고 추천장을 받는다',
        s4ResA: '[명문가의 인연]이 공식적으로 인정되었다!',
        c4: const AcademyStageCondition(
          minYear: 3,
          minSocialStatus: 4,
          minRelationships: {'npc_kyle': 4},
          minDaysSinceLastStep: 75,
        ),
        primaryStat: StatType.wisdom,
        npcId: 'npc_kyle',
        finalThreshold: 14,
      ),
    ),
    // --- 인성 (4단계) ---
    AcademyStoryTrack(
      id: 'story_model_student',
      title: '아카데미의 모범생',
      category: AcademyStoryCategory.character,
      grantTitleId: 'title_model_student',
      grantTitleName: '모범 졸업생',
      effectSummary: '교수 신뢰 · 공공기관 추천 부여',
      stages: _buildFourStageArc(
        s1Title: '1단계: 성실한 출석과 과제',
        s1Desc: '아무도 보지 않는 새벽에도 묵묵히 과제를 챙기는 습관이 눈에 띈다.',
        s1ChoiceA: '계획표를 지켜 빠짐없이 완수한다',
        s1ResA: '담당 교수들이 성실한 태도를 눈여겨보기 시작했다.',
        s1ChoiceB: '어려운 부분은 동기들과 함께 정리한다',
        s1ResB: '배려심 있는 태도가 좋은 평판으로 이어졌다.',
        c1: const AcademyStageCondition(
          minStats: {StatType.wisdom: 11},
          minAnyProfessorRelationship: 2,
          minCompletedEvents: 1,
          minDaysSinceLastStep: 0,
        ),
        s2Title: '2단계: 부정행위 목격',
        s2Desc: '시험 직전, 옆자리 생도가 답안지를 몰래 숨기는 모습을 보았다.',
        s2ChoiceA: '원칙을 지키면서도 공정하게 문제를 바로잡는다',
        s2ResA: '흔들리지 않는 양심이 학교 내 귀감이 되었다.',
        c2: const AcademyStageCondition(
          minStats: {StatType.wisdom: 11},
          minDaysSinceLastStep: 50,
        ),
        s3Title: '3단계: 후배 멘토링 활동',
        s3Desc: '입학 후 방황하는 신입생들을 위해 자발적인 학습 멘토를 맡는다.',
        s3ChoiceA: '기초부터 친절히 이끌어 모두를 합격시킨다',
        s3ResA: '후배들의 존경과 교수진의 신뢰가 두터워졌다.',
        s3ChoiceB: '규율과 복습법을 문서로 정리해 나눈다',
        s3ResB: '깔끔한 자료가 다음 학기까지 전해졌다.',
        c3: const AcademyStageCondition(
          minYear: 2,
          minSocialStatus: 1,
          minDaysSinceLastStep: 65,
        ),
        s4Title: '4단계: 모범 학생 최종 선정',
        s4Desc: '학교 규범과 품격을 대표하는 모범 졸업생 최종 심사가 열린다.',
        s4ChoiceA: '수년간의 성실한 기록으로 심사를 통과한다',
        s4ResA: '모두의 인정 속에 [모범 졸업생] 칭호를 획득했다!',
        c4: const AcademyStageCondition(
          minYear: 3,
          minStats: {StatType.wisdom: 13},
          minSocialStatus: 2,
          minDaysSinceLastStep: 75,
        ),
        primaryStat: StatType.wisdom,
        finalThreshold: 14,
      ),
    ),
    AcademyStoryTrack(
      id: 'story_problem_solver',
      title: '아카데미의 해결사',
      category: AcademyStoryCategory.character,
      grantTitleId: 'title_problem_solver',
      grantTitleName: '아카데미의 해결사',
      effectSummary: '길드 의뢰 신뢰 · 조사 이벤트 우대',
      stages: _buildFourStageArc(
        s1Title: '1단계: 사라진 실습 장비',
        s1Desc: '모의전을 앞두고 귀한 마도 장비가 창고에서 감쪽같이 사라졌다.',
        s1ChoiceA: '발자국과 창문 흔적을 꼼꼼히 추적한다',
        s1ResA: '숨겨 둔 장비를 단숨에 찾아내 이름을 알렸다!',
        s1ChoiceB: '목격자들을 차분히 탐문한다',
        s1ResB: '사소한 증언을 모아 진상을 밝혀냈다.',
        c1: const AcademyStageCondition(
          requiredFlags: ['academy_problem_solved'],
          minDaysSinceLastStep: 0,
        ),
        s2Title: '2단계: 실종된 실습생 수색',
        s2Desc: '뒷산 채집 실습 중 연락이 끊긴 생도를 찾아 나서야 한다.',
        s2ChoiceA: '날카로운 관찰력으로 험한 숲길을 수색한다',
        s2ResA: '지친 생도를 무사히 구조해 큰 박수를 받았다.',
        c2: const AcademyStageCondition(
          minStats: {StatType.dexterity: 12},
          minDaysSinceLastStep: 50,
        ),
        s3Title: '3단계: 습격당한 보급 마차',
        s3Desc: '아카데미로 오던 보급 마차가 외곽에서 마물에게 습격당했다!',
        s3ChoiceA: '기민하게 움직여 마차와 인명을 지켜낸다',
        s3ResA: '용감한 대처로 모험가 길드까지 소문이 닿았다.',
        s3ChoiceB: '교관과 경비대를 신속히 유도해 협공한다',
        s3ResB: '영리한 지휘로 피해를 최소화했다.',
        c3: const AcademyStageCondition(
          minYear: 2,
          minStats: {StatType.vitality: 12},
          minDaysSinceLastStep: 65,
        ),
        s4Title: '4단계: 교내 연쇄 도난 해결',
        s4Desc: '졸업을 앞두고 학교를 뒤흔든 연쇄 사건의 진범을 밝혀야 한다.',
        s4ChoiceA: '모든 단서를 꿰어 진범을 검거한다',
        s4ResA: '완벽한 해결 끝에 [아카데미의 해결사] 칭호를 얻었다!',
        c4: const AcademyStageCondition(
          minYear: 3,
          minStats: {StatType.dexterity: 14, StatType.intelligence: 13},
          minDaysSinceLastStep: 75,
        ),
        primaryStat: StatType.dexterity,
        secondaryStat: StatType.intelligence,
        finalThreshold: 14,
      ),
    ),
    AcademyStoryTrack(
      id: 'story_eternal_companion',
      title: '우정의 증표 — 영원한 동료',
      category: AcademyStoryCategory.character,
      grantTitleId: 'title_eternal_companion',
      grantTitleName: '영원한 동료',
      effectSummary: '동기와의 유대 지속 · 후속 재회 우대',
      stages: _buildFourStageArc(
        s1Title: '1단계: 함께하는 훈련과 공부',
        s1Desc: '엘레나와 짝을 이루어 방과 후 함께 복습하고 몸을 풀었다.',
        s1ChoiceA: '서로의 약점을 꼼꼼히 봐주며 성장한다',
        s1ResA: '어색함이 사라지고 든든한 동반자 의식이 싹텄다.',
        s1ChoiceB: '끝나고 함께 따뜻한 간식을 먹는다',
        s1ResB: '소소한 웃음이 하루의 피로를 씻어 주었다.',
        c1: const AcademyStageCondition(
          minRelationships: {'npc_elena': 3},
          minDaysSinceLastStep: 0,
        ),
        s2Title: '2단계: 숨겨 둔 고민',
        s2Desc: '언제나 강해 보이던 엘레나가 조용히 가문의 기대에 지친 속내를 털어놓았다.',
        s2ChoiceA: '말없이 곁을 지키며 진심으로 응원해 준다',
        s2ResA: '둘 사이의 신뢰가 말로 다 할 수 없이 깊어졌다.',
        c2: const AcademyStageCondition(
          minRelationships: {'npc_elena': 2},
          minDaysSinceLastStep: 55,
        ),
        s3Title: '3단계: 위기의 순간에 내민 손',
        s3Desc: '실습 사고로 곤경에 처한 엘레나를 위해 앞장서야 한다.',
        s3ChoiceA: '망설임 없이 위험을 함께 감당한다',
        s3ResA: '위기를 넘기며 평생 잊지 못할 기억을 남겼다.',
        s3ChoiceB: '교수진을 설득해 공정한 구제를 이끌어낸다',
        s3ResB: '침착한 도움 덕분에 엘레나가 무사히 위기를 벗어났다.',
        c3: const AcademyStageCondition(
          minYear: 2,
          minRelationships: {'npc_elena': 4},
          minDaysSinceLastStep: 65,
        ),
        s4Title: '4단계: 졸업 전 미래의 약속',
        s4Desc: '해 질 녘 언덕 위에서 서로의 징표를 나누며 다시 만날 날을 맹세한다.',
        s4ChoiceA: '언제든 달려오겠다고 굳게 맹세한다',
        s4ResA: '두 사람의 우정이 [영원한 동료]라는 이름으로 새겨졌다!',
        c4: const AcademyStageCondition(
          minYear: 3,
          minRelationships: {'npc_elena': 6},
          minDaysSinceLastStep: 75,
        ),
        primaryStat: StatType.wisdom,
        npcId: 'npc_elena',
        finalThreshold: 12,
      ),
    ),
    AcademyStoryTrack(
      id: 'story_indomitable',
      title: '불굴의 의지',
      category: AcademyStoryCategory.character,
      grantTitleId: 'title_indomitable_will',
      grantTitleName: '불굴의 의지',
      effectSummary: '좌절 극복 경험 · 정신력 보너스',
      stages: _buildFourStageArc(
        s1Title: '1단계: 쓰라린 실패의 기록',
        s1Desc: '기대에 못 미친 실습 결과 앞에서 도망칠지, 마주할지 갈림길에 섰다.',
        s1ChoiceA: '부족한 점을 정직하게 받아들이고 기록한다',
        s1ResA: '쓰지만 분명한 출발점에 다시 섰다.',
        s1ChoiceB: '교수에게 찾아가 기초부터 다시 배우겠다고 청한다',
        s1ResB: '꺾이지 않는 태도에 교수가 진지하게 응했다.',
        c1: const AcademyStageCondition(
          requiredFlags: ['academy_experienced_failure'],
          minDaysSinceLastStep: 0,
        ),
        s2Title: '2단계: 특별 보충 수련',
        s2Desc: '남들이 쉬는 시간에도 약점을 메우기 위해 이를 악물고 버틴다.',
        s2ChoiceA: '끝까지 포기하지 않고 일과를 완주한다',
        s2ResA: '더디지만 분명한 성장이 몸에 배기 시작했다.',
        c2: const AcademyStageCondition(
          minStats: {StatType.vitality: 11},
          minDaysSinceLastStep: 50,
        ),
        s3Title: '3단계: 두 번째 도전',
        s3Desc: '예전에 무릎 꿇었던 바로 그 과제에 다시 맞설 기회가 왔다!',
        s3ChoiceA: '두려움을 떨치고 끝까지 밀어붙인다',
        s3ResA: '과거의 벽을 깨뜨리는 짜릿한 성취를 맛보았다!',
        s3ChoiceB: '차분한 호흡으로 실수를 줄여 돌파한다',
        s3ResB: '안정된 성장으로 주변을 놀라게 했다.',
        c3: const AcademyStageCondition(
          minYear: 2,
          minStats: {StatType.vitality: 12, StatType.wisdom: 11},
          minDaysSinceLastStep: 65,
        ),
        s4Title: '4단계: 끝까지 꺾이지 않는 사람',
        s4Desc: '가장 힘겨웠던 시련을 딛고 마지막 졸업 평가 앞에 당당히 선다.',
        s4ChoiceA: '모든 노력을 쏟아부어 재도전을 완수한다',
        s4ResA: '천재보다 단단한 [불굴의 의지]를 인정받았다!',
        c4: const AcademyStageCondition(
          minYear: 3,
          minStats: {StatType.vitality: 14, StatType.wisdom: 13},
          minDaysSinceLastStep: 75,
        ),
        primaryStat: StatType.vitality,
        secondaryStat: StatType.wisdom,
        finalThreshold: 14,
      ),
    ),
    // --- 비밀 & 특별 (4단계) ---
    AcademyStoryTrack(
      id: 'story_forbidden_book',
      title: '금서의 열람자',
      category: AcademyStoryCategory.secret,
      grantTitleId: 'title_forbidden_reader',
      grantTitleName: '금서의 열람자',
      effectSummary: '고대 지식 및 역사 도감 단서 해금',
      stages: _buildFourStageArc(
        s1Title: '1단계: 금서고의 봉인된 문',
        s1Desc: '대도서관 깊은 곳에서 출입이 금지된 오래된 문헌을 목격했다.',
        s1ChoiceA: '사서에게 정중히 열람 절차를 묻는다',
        s1ResA: '깐깐한 사서가 조건부로 짧은 열람을 허락했다.',
        s1ChoiceB: '목록의 제목만 조용히 기억해 둔다',
        s1ResB: '왕국 건국 이전의 비밀 키워드를 얻었다.',
        c1: const AcademyStageCondition(
          minStats: {StatType.intelligence: 13},
          minAnyProfessorRelationship: 2,
          minDaysSinceLastStep: 0,
        ),
        s2Title: '2단계: 고대 문자 해독',
        s2Desc: '흐릿하게 바랜 문헌 속 고대 문자의 의미를 해석해야 한다.',
        s2ChoiceA: '사전과 비교해 핵심 구절을 필사한다',
        s2ResA: '천공의 낙성 이전 시대의 흔적이 드러났다!',
        c2: const AcademyStageCondition(
          minYear: 2,
          minStats: {StatType.intelligence: 14},
          minDaysSinceLastStep: 60,
        ),
        s3Title: '3단계: 사라진 페이지 추적',
        s3Desc: '누군가 몰래 책의 핵심 장을 찢어 간 흔적을 발견했다.',
        s3ChoiceA: '남은 잉크 자국을 따라 절도범을 쫓는다',
        s3ResA: '금서의 조각을 되찾으며 숨겨진 진실에 다가섰다.',
        s3ChoiceB: '사서와 협력해 조용히 경비를 강화한다',
        s3ResB: '사서의 전폭적인 신뢰를 얻었다.',
        c3: const AcademyStageCondition(
          minYear: 2,
          minStats: {StatType.wisdom: 12},
          minDaysSinceLastStep: 70,
        ),
        s4Title: '4단계: 금서고의 인정',
        s4Desc: '금서를 지키는 마지막 문답 시험이 기다리고 있다.',
        s4ChoiceA: '얻은 지식의 무게를 증명하고 허락을 받는다',
        s4ResA: '비밀을 다룰 자격을 얻어 [금서의 열람자]가 되었다!',
        c4: const AcademyStageCondition(
          minYear: 3,
          minStats: {StatType.intelligence: 16, StatType.wisdom: 13},
          minDaysSinceLastStep: 75,
        ),
        primaryStat: StatType.intelligence,
        secondaryStat: StatType.wisdom,
        codexId: 'history_kingdom_founding',
        codexCategory: 'history',
        finalThreshold: 16,
      ),
    ),
    AcademyStoryTrack(
      id: 'story_night_patrol',
      title: '밤의 순찰자',
      category: AcademyStoryCategory.secret,
      grantTitleId: 'title_night_patroller',
      grantTitleName: '밤의 순찰자',
      effectSummary: '민첩·잠입 판정 +6%',
      stages: _buildFourStageArc(
        s1Title: '1단계: 폐쇄 구관의 불빛',
        s1Desc: '통금 이후 아무도 없어야 할 구관 창문에 희미한 등불이 흔들렸다.',
        s1ChoiceA: '기척을 죽이고 창문 너머를 살핀다',
        s1ResA: '수상한 발소리와 지하로 이어지는 흔적을 확인했다.',
        s1ChoiceB: '다음 날을 위해 경로를 머릿속에 새긴다',
        s1ResB: '야간 교정의 사각지대를 파악했다.',
        c1: const AcademyStageCondition(
          minStats: {StatType.dexterity: 13},
          minCompletedEvents: 2,
          minDaysSinceLastStep: 0,
        ),
        s2Title: '2단계: 지하 통로의 비밀 모임',
        s2Desc: '오래된 수로 너머에 모이는 학생들의 정체를 밝혀야 한다.',
        s2ChoiceA: '잠입해 대화를 엿듣고 목적을 파악한다',
        s2ResA: '단순한 장난이 아닌 금지된 물건 거래가 있음을 알게 되었다!',
        c2: const AcademyStageCondition(
          minYear: 2,
          minStats: {StatType.dexterity: 13},
          minDaysSinceLastStep: 55,
        ),
        s3Title: '3단계: 기숙사 연속 분실 사건',
        s3Desc: '한밤중 사라진 물건들을 회수하기 위해 함정을 설치한다.',
        s3ChoiceA: '재빠른 매복으로 범인을 붙잡는다',
        s3ResA: '비밀 통로의 열쇠를 손에 넣고 큰 공을 세웠다.',
        s3ChoiceB: '흔적을 남겨 스스로 물건을 돌려놓게 만든다',
        s3ResB: '아무도 다치지 않고 소란을 조용히 잠재웠다.',
        c3: const AcademyStageCondition(
          minYear: 2,
          minStats: {StatType.dexterity: 14},
          minDaysSinceLastStep: 65,
        ),
        s4Title: '4단계: 아카데미의 그림자 수호',
        s4Desc: '밤의 질서를 위협하는 마지막 밀회를 막아내야 한다!',
        s4ChoiceA: '어둠 속에서 단번에 제압해 비밀을 봉한다',
        s4ResA: '밤의 교정을 지켜 낸 [밤의 순찰자]로 기억되었다!',
        c4: const AcademyStageCondition(
          minYear: 3,
          minStats: {StatType.dexterity: 16},
          minDaysSinceLastStep: 75,
        ),
        primaryStat: StatType.dexterity,
        finalThreshold: 15,
      ),
    ),
    AcademyStoryTrack(
      id: 'story_forgotten_research',
      title: '사라진 교수의 연구',
      category: AcademyStoryCategory.secret,
      grantTitleId: 'title_forgotten_heir',
      grantTitleName: '잊힌 연구의 계승자',
      effectSummary: '마왕 관련 초기 단서 계승',
      stages: _buildFourStageArc(
        s1Title: '1단계: 먼지 쌓인 빈 연구실',
        s1Desc: '장기 휴직한 교수의 책상 아래에서 봉인된 노트 한 권을 발견했다.',
        s1ChoiceA: '조심스럽게 메모의 첫 장을 해독한다',
        s1ResA: '검은 마력 반응에 관한 심상치 않은 기록이 담겨 있었다.',
        s1ChoiceB: '사건 일지를 챙겨 두고 흔적을 지운다',
        s1ResB: '아무도 눈치채지 못한 채 귀한 단서를 확보했다.',
        c1: const AcademyStageCondition(
          minYear: 2,
          minStats: {StatType.intelligence: 14},
          minAnyProfessorRelationship: 3,
          minDaysSinceLastStep: 0,
        ),
        s2Title: '2단계: 숨겨진 실험 좌표',
        s2Desc: '노트에 적힌 좌표가 아카데미 지하와 외곽 유적을 가리킨다.',
        s2ChoiceA: '계산을 검증해 정확한 위치를 복원한다',
        s2ResA: '교수가 갑자기 떠나야 했던 이유가 보이기 시작했다!',
        c2: const AcademyStageCondition(
          minYear: 2,
          minStats: {StatType.intelligence: 14, StatType.wisdom: 12},
          minDaysSinceLastStep: 60,
        ),
        s3Title: '3단계: 중단된 장치 복원',
        s3Desc: '실험 흔적에 남은 마력 측정 장치를 안전하게 재가동해야 한다.',
        s3ChoiceA: '정교하게 마력을 조절해 기록을 추출한다',
        s3ResA: '마왕의 봉인이 흔들리고 있다는 충격적인 파형을 보았다.',
        s3ChoiceB: '안전장치를 우선 보강해 폭발을 막는다',
        s3ResB: '위기를 막고 핵심 수식 일부를 지켜냈다.',
        c3: const AcademyStageCondition(
          minYear: 3,
          minStats: {StatType.intelligence: 15},
          minGold: 30,
          minDaysSinceLastStep: 65,
        ),
        s4Title: '4단계: 연구의 계승 선언',
        s4Desc: '멈춰 선 연구 일지의 마지막 장에 당신의 이름을 새길 시간이다.',
        s4ChoiceA: '위험한 진실을 짊어지고 연구를 계승한다',
        s4ResA: '[잊힌 연구의 계승자]로서 거대한 서사의 실마리를 이어받았다!',
        c4: const AcademyStageCondition(
          minYear: 3,
          minStats: {StatType.intelligence: 16, StatType.wisdom: 14},
          minDaysSinceLastStep: 75,
        ),
        primaryStat: StatType.intelligence,
        secondaryStat: StatType.wisdom,
        codexId: 'item_black_crystal',
        codexCategory: 'item',
        finalThreshold: 16,
      ),
    ),
    AcademyStoryTrack(
      id: 'story_student_council',
      title: '학생회의 중심',
      category: AcademyStoryCategory.special,
      grantTitleId: 'title_student_council',
      grantTitleName: '학생회의 중심',
      effectSummary: '정치·행정 평판 상승',
      stages: _buildFourStageArc(
        s1Title: '1단계: 학생회 서기 지원',
        s1Desc: '예산안과 공지문을 정리할 학생회 임시 서기를 모집한다.',
        s1ChoiceA: '꼼꼼한 정산안으로 신뢰를 얻는다',
        s1ResA: '학생회 임원들이 당신을 유망한 후배로 눈여겨보았다.',
        s1ChoiceB: '생도들의 불편 사항을 정리해 제안한다',
        s1ResB: '현장 감각이 뛰어나다는 호평을 들었다.',
        c1: const AcademyStageCondition(
          minSocialStatus: 2,
          minAnyFriendRelationship: 2,
          minDaysSinceLastStep: 0,
        ),
        s2Title: '2단계: 학교 운영 안건 통과',
        s2Desc: '보수적인 교수진과 학생들 사이의 의견 차이를 좁혀야 한다.',
        s2ChoiceA: '설득력 있는 발표로 안건을 통과시킨다',
        s2ResA: '기숙사와 시설 예산이 개선되며 지지가 치솟았다!',
        c2: const AcademyStageCondition(
          minYear: 2,
          minSocialStatus: 2,
          minGold: 20,
          minDaysSinceLastStep: 60,
        ),
        s3Title: '3단계: 학생회장 선거전',
        s3Desc: '강력한 귀족 후보와 맞붙는 전교 학생회장 선거가 시작되었다.',
        s3ChoiceA: '모두에게 열린 공약으로 지지를 끌어모은다',
        s3ResA: '귀족과 평민 모두의 표심을 얻어 결선에 올랐다!',
        s3ChoiceB: '체계적인 재정 개혁안으로 유권자를 설득한다',
        s3ResB: '실리적인 공약이 큰 반향을 일으켰다.',
        c3: const AcademyStageCondition(
          minYear: 2,
          minSocialStatus: 3,
          minGold: 35,
          minDaysSinceLastStep: 70,
        ),
        s4Title: '4단계: 임기 완수와 인계',
        s4Desc: '한 해의 운영을 성공적으로 마치고 학교를 대표해 연설한다.',
        s4ChoiceA: '역대 최고의 학생회 운영으로 박수를 받는다',
        s4ResA: '정치·행정계에 이름을 새긴 [학생회의 중심]이 되었다!',
        c4: const AcademyStageCondition(
          minYear: 3,
          minSocialStatus: 4,
          minStats: {StatType.wisdom: 14},
          minDaysSinceLastStep: 75,
        ),
        primaryStat: StatType.wisdom,
        finalThreshold: 14,
      ),
    ),
    AcademyStoryTrack(
      id: 'story_festival_star',
      title: '축제의 주인공',
      category: AcademyStoryCategory.special,
      grantTitleId: 'title_festival_star',
      grantTitleName: '축제의 주인공',
      effectSummary: '대중 평판 · 사교 열정 관리 우대',
      stages: _buildFourStageArc(
        s1Title: '1단계: 축제 준비위 합류',
        s1Desc: '교내 축제의 조명과 무대 동선을 짤 준비 위원을 찾는다.',
        s1ChoiceA: '기발한 연출 아이디어를 제안한다',
        s1ResA: '분위기가 한층 살아나며 팀의 에이스로 떠올랐다!',
        s1ChoiceB: '예산과 물자 조달을 완벽하게 정리한다',
        s1ResB: '든든한 기획력으로 신뢰를 얻었다.',
        c1: const AcademyStageCondition(
          minSocialStatus: 1,
          minAnyFriendRelationship: 2,
          minDaysSinceLastStep: 0,
        ),
        s2Title: '2단계: 상인 협찬 유치',
        s2Desc: '아르카디아 상인들과 협상해 축제 물자와 홍보비를 따내야 한다.',
        s2ChoiceA: '화려한 홍보 계획으로 협찬을 이끌어낸다',
        s2ResA: '예산이 두 배로 늘어나 축제 준비에 탄력이 붙었다!',
        c2: const AcademyStageCondition(
          minYear: 2,
          minGold: 25,
          minDaysSinceLastStep: 55,
        ),
        s3Title: '3단계: 본무대 위기 수습',
        s3Desc: '갑작스러운 악천후로 야외 공연이 취소될 위기에 놓였다!',
        s3ChoiceA: '강당과 마법 조명을 활용해 실내 축제로 전환한다',
        s3ResA: '오히려 더 환상적인 무대가 탄생하며 열기가 폭발했다.',
        s3ChoiceB: '관객 참여형 요리·게임 대회를 즉석 개막한다',
        s3ResB: '웃음이 끊이지 않는 최고의 추억이 되었다.',
        c3: const AcademyStageCondition(
          minYear: 2,
          minSocialStatus: 2,
          minDaysSinceLastStep: 65,
        ),
        s4Title: '4단계: 전설적인 피날레',
        s4Desc: '수천 명이 모인 졸업 전 마지막 축제의 총괄 지휘를 맡는다!',
        s4ChoiceA: '화려한 등불과 피날레로 대미를 장식한다',
        s4ResA: '모두의 환호 속에 [축제의 주인공]으로 등극했다!',
        c4: const AcademyStageCondition(
          minYear: 3,
          minSocialStatus: 3,
          minDaysSinceLastStep: 75,
        ),
        primaryStat: StatType.dexterity,
        secondaryStat: StatType.wisdom,
        finalThreshold: 14,
      ),
    ),
    AcademyStoryTrack(
      id: 'story_hidden_hero',
      title: '아카데미의 숨겨진 영웅',
      category: AcademyStoryCategory.special,
      grantTitleId: 'title_hidden_hero',
      grantTitleName: '아카데미의 숨겨진 영웅',
      effectSummary: '왕실 신뢰 · 고대 유적 단서 획득',
      stages: _buildFourStageArc(
        s1Title: '1단계: 교정의 미세한 진동',
        s1Desc: '아무도 신경 쓰지 않는 구관 바닥에서 기묘한 마력 진동을 느꼈다.',
        s1ChoiceA: '발밑의 석조 문양을 기록하고 조사한다',
        s1ResA: '아카데미 설립자가 남긴 고대 결계의 흔적을 발견했다!',
        s1ChoiceB: '교수 몰래 진동 주기를 측정한다',
        s1ResB: '밤마다 약해지는 균열의 패턴을 파악했다.',
        c1: const AcademyStageCondition(
          minYear: 2,
          minStats: {StatType.wisdom: 13},
          requiredFlags: ['academy_problem_solved'],
          minDaysSinceLastStep: 0,
        ),
        s2Title: '2단계: 지하 결계실 진입',
        s2Desc: '굳게 닫힌 석문을 넘어 수백 년 만에 지하 결계실에 발을 들였다.',
        s2ChoiceA: '설립자의 경고문을 읽고 균열을 진단한다',
        s2ResA: '검은 마력이 학교 아래까지 스며들고 있음을 확인했다!',
        c2: const AcademyStageCondition(
          minYear: 2,
          minStats: {StatType.wisdom: 13, StatType.vitality: 12},
          minDaysSinceLastStep: 60,
        ),
        s3Title: '3단계: 정화 마석 조달',
        s3Desc: '결계를 유지하기 위해 고순도 마력석을 조달해 보강해야 한다.',
        s3ChoiceA: '자금을 털어 마석을 구하고 결계를 안정시킨다',
        s3ResA: '재앙의 전조를 조용히 억누르는 데 성공했다.',
        s3ChoiceB: '교단과 마탑의 잔여 재료를 몰래 조합한다',
        s3ResB: '아슬아슬하게 임시 방어선을 세웠다.',
        c3: const AcademyStageCondition(
          minYear: 3,
          minGold: 45,
          minStats: {StatType.intelligence: 13},
          minDaysSinceLastStep: 70,
        ),
        s4Title: '4단계: 아무도 모르는 결전',
        s4Desc: '축제의 함성 아래, 학교를 삼키려는 검은 균열을 혼자 막아야 한다!',
        s4ChoiceA: '혼신의 힘을 다해 결계를 완전히 봉인한다',
        s4ResA: '이름 없는 공적으로 왕실 기록에 [아카데미의 숨겨진 영웅]으로 남았다!',
        c4: const AcademyStageCondition(
          minYear: 3,
          minStats: {StatType.wisdom: 15, StatType.vitality: 14},
          minSocialStatus: 3,
          minDaysSinceLastStep: 75,
        ),
        primaryStat: StatType.wisdom,
        secondaryStat: StatType.vitality,
        codexId: 'region_north_ruin',
        codexCategory: 'region',
        finalThreshold: 15,
      ),
    ),
    // --- 방학 전용 스토리 8종 (1회 체험 보상형 · 칭호 즉시 지급 없음!) ---
    const AcademyStoryTrack(
      id: 'vac_summer_trip',
      title: '방학: 첫 번째 여름 여행',
      category: AcademyStoryCategory.vacation,
      effectSummary: '친구와의 추억 · 열정 크게 회복',
      onlyOnBreak: true,
      stages: [
        AcademyStoryStage(
          title: '친구의 고향 축제 초대장',
          description: '방학을 맞아 동기들이 근교 마을의 여름 축제에 함께 가자고 초대장을 보냈다!',
          condition: AcademyStageCondition(minDaysSinceLastStep: 60),
          durationDays: 3,
          passionCost: 0,
          choices: [
            AcademyStoryChoice(
              id: 'go_trip',
              label: '즐겁게 따라나서며 추억을 쌓는다',
              resultText: '시원한 바람과 축제의 등불 아래 우정이 한층 깊어졌다!',
              passionDelta: 14,
              relationshipTarget: 'npc_miria',
              relationshipDelta: 3,
            ),
          ],
        ),
      ],
    ),
    const AcademyStoryTrack(
      id: 'vac_hometown',
      title: '방학: 고향 방문',
      category: AcademyStoryCategory.vacation,
      effectSummary: '열정 회복 · 소량의 지원금',
      onlyOnBreak: true,
      stages: [
        AcademyStoryStage(
          title: '오랜만의 귀향',
          description: '가족과 고향 사람들이 훌쩍 자란 당신을 따뜻하게 맞아 주었다.',
          condition: AcademyStageCondition(minDaysSinceLastStep: 60),
          durationDays: 3,
          passionCost: 0,
          choices: [
            AcademyStoryChoice(
              id: 'rest_home',
              label: '집밥을 먹으며 푹 쉬고 가족과 이야기한다',
              resultText: '따뜻한 응원 덕분에 지쳤던 열정이 회복되었다.',
              passionDelta: 18,
              goldDelta: 20,
            ),
          ],
        ),
      ],
    ),
    const AcademyStoryTrack(
      id: 'vac_guild',
      title: '방학: 모험가 길드 견습',
      category: AcademyStoryCategory.vacation,
      effectSummary: '실전 경험과 골드 획득',
      onlyOnBreak: true,
      stages: [
        AcademyStoryStage(
          title: '초보 의뢰 체험',
          description: '방학 동안 모험가 길드에서 베테랑 아리아와 함께 채집·호위 의뢰를 도왔다.',
          condition: AcademyStageCondition(minDaysSinceLastStep: 60),
          durationDays: 4,
          passionCost: 6,
          choices: [
            AcademyStoryChoice(
              id: 'guild_work',
              label: '성실히 임무를 완수한다',
              resultText: '보수금과 함께 실전 감각을 크게 끌어올렸다.',
              statDeltas: {StatType.strength: 0.6, StatType.vitality: 0.5},
              goldDelta: 30,
              relationshipTarget: 'npc_aria',
              relationshipDelta: 2,
              codexId: 'npc_aria',
              codexCategory: 'character',
            ),
          ],
        ),
      ],
    ),
    const AcademyStoryTrack(
      id: 'vac_villa',
      title: '방학: 귀족의 별장 초대',
      category: AcademyStoryCategory.vacation,
      effectSummary: '사교 인맥 · 지위 상승',
      onlyOnBreak: true,
      stages: [
        AcademyStoryStage(
          title: '호숫가 별장의 연회',
          description: '유력 가문의 여름 별장에서 여러 귀족들과 교류할 기회가 찾아왔다.',
          condition: AcademyStageCondition(
            minSocialStatus: 1,
            minDaysSinceLastStep: 60,
          ),
          durationDays: 3,
          passionCost: 5,
          choices: [
            AcademyStoryChoice(
              id: 'villa_social',
              label: '우아하게 대화하며 인맥을 넓힌다',
              resultText: '귀족들의 호평을 받으며 평판과 선물을 챙겼다.',
              socialDelta: 1,
              goldDelta: 25,
              relationshipTarget: 'npc_kyle',
              relationshipDelta: 2,
            ),
          ],
        ),
      ],
    ),
    const AcademyStoryTrack(
      id: 'vac_lab_assist',
      title: '방학: 교수 연구실 보조',
      category: AcademyStoryCategory.vacation,
      effectSummary: '지능 상승 · 연구 수당',
      onlyOnBreak: true,
      stages: [
        AcademyStoryStage(
          title: '방학 연구 프로젝트',
          description: '세리아 교수의 연구실에서 고대 마력 변환식을 정리할 조수를 찾고 있다.',
          condition: AcademyStageCondition(
            minStats: {StatType.intelligence: 11},
            minDaysSinceLastStep: 60,
          ),
          durationDays: 4,
          passionCost: 6,
          choices: [
            AcademyStoryChoice(
              id: 'lab_help',
              label: '조수로 지원해 계산을 돕는다',
              resultText: '어려운 이론을 깨우치며 수당과 신뢰를 얻었다.',
              statDeltas: {StatType.intelligence: 0.9},
              goldDelta: 22,
              relationshipTarget: 'npc_seria',
              relationshipDelta: 2,
            ),
          ],
        ),
      ],
    ),
    const AcademyStoryTrack(
      id: 'vac_north_expedition',
      title: '방학: 북부 원정 견학',
      category: AcademyStoryCategory.vacation,
      effectSummary: '지역 도감 단서 · 민첩/체력 상승',
      onlyOnBreak: true,
      stages: [
        AcademyStoryStage(
          title: '설원의 경계선',
          description: '프로스트하임 입구까지 이어지는 견학단에 참가해 혹한의 환경을 몸소 체험했다.',
          condition: AcademyStageCondition(
            minYear: 2,
            minStats: {StatType.vitality: 12},
            minDaysSinceLastStep: 60,
          ),
          durationDays: 4,
          passionCost: 6,
          choices: [
            AcademyStoryChoice(
              id: 'explore_edge',
              label: '지형과 마물의 흔적을 꼼꼼히 기록한다',
              resultText: '생존 능력과 북부 지역 기록을 함께 얻었다.',
              statDeltas: {StatType.vitality: 0.6, StatType.dexterity: 0.6},
              codexId: 'region_frostheim',
              codexCategory: 'region',
            ),
          ],
        ),
      ],
    ),
    const AcademyStoryTrack(
      id: 'vac_temple_service',
      title: '방학: 대성당 신전 봉사',
      category: AcademyStoryCategory.vacation,
      effectSummary: '정신력 상승 · 평판 및 열정 회복',
      onlyOnBreak: true,
      stages: [
        AcademyStoryStage(
          title: '치유소 봉사 활동',
          description: '방학 동안 대성당에서 부상자와 아이들을 돌보는 봉사 활동이 열린다.',
          condition: AcademyStageCondition(minDaysSinceLastStep: 60),
          durationDays: 3,
          passionCost: 0,
          choices: [
            AcademyStoryChoice(
              id: 'help_heal',
              label: '성심껏 환자들을 돕고 기도한다',
              resultText: '따뜻한 감사 속에 마음이 맑아지고 정신력이 크게 자랐다.',
              statDeltas: {StatType.wisdom: 0.8},
              passionDelta: 8,
              socialDelta: 1,
            ),
          ],
        ),
      ],
    ),
    const AcademyStoryTrack(
      id: 'vac_workshop',
      title: '방학: 장인 공방 견습',
      category: AcademyStoryCategory.vacation,
      effectSummary: '민첩/지능 상승 · 제작 보수',
      onlyOnBreak: true,
      stages: [
        AcademyStoryStage(
          title: '마도 부품 조립',
          description: '수도 유명 공방의 장인 밑에서 짧은 견습 과정을 밟는다.',
          condition: AcademyStageCondition(minDaysSinceLastStep: 60),
          durationDays: 4,
          passionCost: 6,
          choices: [
            AcademyStoryChoice(
              id: 'craft_parts',
              label: '밤낮으로 부품을 깎고 조립한다',
              resultText: '정교한 손기술과 함께 견습 수당을 받았다.',
              statDeltas: {StatType.dexterity: 0.7, StatType.intelligence: 0.5},
              goldDelta: 24,
            ),
          ],
        ),
      ],
    ),
  ];

  /// 선택지의 판정 성공 확률 계산.
  double calculateChoiceChance(Character character, AcademyStoryChoice choice) {
    if (choice.checkStat == null || choice.checkThreshold == null) return 1.0;
    final statVal = character.stats.getValue(choice.checkStat!);
    final passionMod = (character.passion - 50) * 0.004;
    return (0.58 + (statVal - choice.checkThreshold!) * 0.08 + passionMod)
        .clamp(0.15, 0.95);
  }

  /// 선택지 판정 실행 (성공 시 다음 챕터 진급, 실패 시 30일 후 재도전).
  bool resolveChoiceCheck(
    Character character,
    AcademyStoryChoice choice, {
    RandomProvider? randomProvider,
  }) {
    final chance = calculateChoiceChance(character, choice);
    if (chance >= 1.0) return true;
    final rng = randomProvider ?? RandomProvider();
    return rng.nextDouble() < chance;
  }

  /// 현재 해금 조건과 대기 시간을 모두 만족하는 아카데미 스토리 단계(최대 2개)를 반환한다.
  List<({AcademyStoryTrack track, int stageIndex, AcademyStoryStage stage})>
  availableStagesFor(Character character) {
    if (character.academyPhase != AcademyPhase.enrolled) return const [];
    final isBreak = character.academyTerm.isBreak;
    final list =
        <({AcademyStoryTrack track, int stageIndex, AcademyStoryStage stage})>[];

    for (final track in tracks) {
      if (track.preferredClassId != null &&
          track.preferredClassId != character.classId) {
        continue;
      }
      if (track.onlyOnBreak && !isBreak) continue;
      if (!track.onlyOnBreak && isBreak) continue;
      final step = character.academyStorySteps[track.id] ?? 0;
      if (step >= track.stages.length) continue;
      final stage = track.stages[step];
      if (!stage.condition.isMet(character, track.id)) continue;
      list.add((track: track, stageIndex: step, stage: stage));
    }

    list.sort((a, b) {
      final aProg = (character.academyStorySteps[a.track.id] ?? 0) > 0 ? 0 : 1;
      final bProg = (character.academyStorySteps[b.track.id] ?? 0) > 0 ? 0 : 1;
      if (aProg != bProg) return aProg.compareTo(bProg);
      final aPref = a.track.preferredClassId == character.classId ? 0 : 1;
      final bPref = b.track.preferredClassId == character.classId ? 0 : 1;
      return aPref.compareTo(bPref);
    });

    return list.take(2).toList();
  }

  /// 해금 조건 미달 또는 대기 중인 다음 아카데미 스토리 목표 안내(최대 3개, 읽기 전용).
  List<
    ({
      AcademyStoryTrack track,
      int stageIndex,
      AcademyStoryStage stage,
      List<String> unmetConditions,
    })
  >
  lockedStageTeasers(Character character) {
    if (character.academyPhase != AcademyPhase.enrolled) return const [];
    final isBreak = character.academyTerm.isBreak;
    final list =
        <
          ({
            AcademyStoryTrack track,
            int stageIndex,
            AcademyStoryStage stage,
            List<String> unmetConditions,
          })
        >[];

    for (final track in tracks) {
      if (track.preferredClassId != null &&
          track.preferredClassId != character.classId) {
        continue;
      }
      if (track.onlyOnBreak && !isBreak) continue;
      if (!track.onlyOnBreak && isBreak) continue;
      final step = character.academyStorySteps[track.id] ?? 0;
      if (step >= track.stages.length) continue;
      final stage = track.stages[step];
      final unmet = stage.condition.describeUnmet(character, track.id);
      if (unmet.isEmpty) continue;
      list.add((
        track: track,
        stageIndex: step,
        stage: stage,
        unmetConditions: unmet,
      ));
    }

    list.sort((a, b) {
      final aProg = (character.academyStorySteps[a.track.id] ?? 0) > 0 ? 0 : 1;
      final bProg = (character.academyStorySteps[b.track.id] ?? 0) > 0 ? 0 : 1;
      if (aProg != bProg) return aProg.compareTo(bProg);
      return a.unmetConditions.length.compareTo(b.unmetConditions.length);
    });
    return list.take(5).toList();
  }

  ({AcademyStoryTrack track, AcademyStoryStage stage})? findStage(
    String trackId,
    int stageIndex,
  ) {
    for (final track in tracks) {
      if (track.id != trackId) continue;
      if (stageIndex < 0 || stageIndex >= track.stages.length) return null;
      return (track: track, stage: track.stages[stageIndex]);
    }
    return null;
  }

  /// 졸업식 미니 엔딩 평가.
  ///
  /// 칭호는 해당하는 모든 챕터(4~5단계)를 실제로 완수했을 때만 보유하며,
  /// 아무 스토리도 완수하지 못하면 칭호 없이 '평범한 졸업생'으로 졸업한다!
  GraduationEvaluation evaluateGraduation(Character character) {
    final scores = character.reportCards.map((c) => c.totalScore).toList();
    final avg = scores.isEmpty
        ? (character.stats.total * 1.15).clamp(40.0, 96.0)
        : scores.reduce((a, b) => a + b) / scores.length;

    final earnedIds = Set<String>.from(character.academyTitles);
    final hasValedictorian = earnedIds.contains('title_valedictorian');
    final String rank;
    var bonusGold = 0;
    var bonusSocial = 0;

    if (hasValedictorian) {
      rank = '수석 졸업생';
      bonusGold = 50;
      bonusSocial = 2;
    } else if (avg >= 82 && character.reportCards.length >= 2) {
      rank = '우수 졸업생';
      bonusGold = 15;
    } else {
      rank = '평범한 졸업생';
    }

    final titleInfos = earnedIds
        .map((id) => titleCatalog[id])
        .whereType<AcademyTitleInfo>()
        .toList();

    final topRel = character.relationships.entries
        .where((e) => e.value > 0)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final farewell = topRel.isEmpty
        ? '조용히 짐을 꾸린 당신은 넓은 대륙을 향해 첫 발을 내디뎠다.'
        : '정든 동기들과 교수가 교문 앞까지 배웅하며 다시 만날 날을 기약했다.';

    return GraduationEvaluation(
      academicRank: rank,
      averageScore: avg,
      titles: titleInfos,
      valedictorianBonusGold: bonusGold,
      valedictorianBonusSocial: bonusSocial,
      farewellText: farewell,
    );
  }
}
