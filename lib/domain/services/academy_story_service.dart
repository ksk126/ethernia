import '../config/game_config.dart';
import '../models/character.dart';
import '../models/stats.dart';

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

/// 아카데미 스토리 단일 선택지.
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
}

/// 아카데미 스토리 단계 해금 조건 (능력치·지위·자금·호감도·플래그·대기 일수).
class AcademyStageCondition {
  const AcademyStageCondition({
    this.minYear,
    this.minStats = const {},
    this.minSocialStatus,
    this.minGold,
    this.minRelationships = const {},
    this.requiredFlags = const [],
    this.minDaysSinceLastStep = 21,
  });

  final int? minYear;
  final Map<StatType, double> minStats;
  final int? minSocialStatus;
  final int? minGold;
  final Map<String, int> minRelationships;
  final List<String> requiredFlags;
  final int minDaysSinceLastStep;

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
        final name = _npcLabels[entry.key] ?? entry.key;
        unmet.add('$name 호감도 $cur/${entry.value}');
      }
    }
    for (final flag in requiredFlags) {
      if (!character.flags.contains(flag)) {
        unmet.add('선행 조건 필요');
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

/// 아카데미 소규모 장기 스토리 단계 정의.
class AcademyStoryStage {
  const AcademyStoryStage({
    required this.title,
    required this.description,
    required this.choices,
    this.condition = const AcademyStageCondition(minDaysSinceLastStep: 0),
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
class AcademyStoryTrack {
  const AcademyStoryTrack({
    required this.id,
    required this.title,
    required this.category,
    required this.grantTitleId,
    required this.grantTitleName,
    required this.effectSummary,
    required this.stages,
    this.minYear = 1,
    this.onlyOnBreak = false,
    this.preferredClassId,
  });

  final String id;
  final String title;
  final AcademyStoryCategory category;
  final String grantTitleId;
  final String grantTitleName;
  final String effectSummary;
  final List<AcademyStoryStage> stages;
  final int minYear;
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

/// 아카데미 장기 스토리(중복 진행)·방학 전용 스토리·졸업 칭호 및 효과를 관리하는 순수 도메인 서비스.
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
      effectSummary: '귀족 이벤트 우대 · 초기 지위 상승',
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

  static const List<AcademyStoryTrack> tracks = [
    // --- 학업 ---
    AcademyStoryTrack(
      id: 'story_valedictorian',
      title: '아카데미의 정점 — 수석 경쟁',
      category: AcademyStoryCategory.academic,
      grantTitleId: 'title_valedictorian',
      grantTitleName: '수석 졸업생',
      effectSummary: '지식 판정 +6% · 졸업 지원금 +50G',
      stages: [
        AcademyStoryStage(
          title: '라이벌의 도전장',
          description: '성적 우수자인 동기가 조용히 다가왔다. "졸업까지 수석 자리를 지킬 수 있을지 두고 보자."',
          condition: AcademyStageCondition(
            minStats: {StatType.intelligence: 11},
            minDaysSinceLastStep: 0,
          ),
          durationDays: 3,
          passionCost: 5,
          choices: [
            AcademyStoryChoice(
              id: 'accept_rival',
              label: '정정당당히 경쟁을 받아들인다',
              resultText: '경쟁심이 불타올라 학업 의욕이 크게 솟았다!',
              statDeltas: {StatType.intelligence: 0.6, StatType.wisdom: 0.4},
              passionDelta: 4,
              relationshipTarget: 'npc_rival',
              relationshipDelta: 2,
            ),
            AcademyStoryChoice(
              id: 'smile_humble',
              label: '가볍게 웃으며 각자 최선을 다하자고 답한다',
              resultText: '품격 있는 태도로 동기들의 호감을 샀다.',
              statDeltas: {StatType.wisdom: 0.6},
              socialDelta: 1,
              relationshipTarget: 'npc_rival',
              relationshipDelta: 3,
            ),
          ],
        ),
        AcademyStoryStage(
          title: '경쟁자의 위기와 졸업 논문',
          description: '가문이 어려워진 경쟁자가 학업을 포기하려 한다. 동시에 당신의 졸업 논문 제출 날이 다가온다.',
          condition: AcademyStageCondition(
            minYear: 2,
            minStats: {StatType.intelligence: 14, StatType.wisdom: 12},
            minRelationships: {'npc_rival': 2},
            minDaysSinceLastStep: 28,
          ),
          durationDays: 4,
          passionCost: 7,
          choices: [
            AcademyStoryChoice(
              id: 'help_and_finish',
              label: '라이벌을 돕고 함께 논문을 완성한다',
              resultText: '밤샘 준비로 피곤했지만 모두의 박수를 받으며 최우수 평가를 받았다!',
              statDeltas: {StatType.intelligence: 0.8, StatType.wisdom: 0.8},
              passionDelta: -4,
              socialDelta: 2,
              relationshipTarget: 'npc_rival',
              relationshipDelta: 4,
            ),
            AcademyStoryChoice(
              id: 'focus_thesis',
              label: '내 졸업 논문에만 전력투구한다',
              resultText: '완벽한 논문을 제출해 교수진의 극찬을 이끌어냈다.',
              statDeltas: {StatType.intelligence: 1.2},
              passionDelta: -5,
              goldDelta: 20,
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'story_disciple',
      title: '교수의 총애 — 특별한 제자',
      category: AcademyStoryCategory.academic,
      grantTitleId: 'title_favorite_disciple',
      grantTitleName: '교수의 수제자',
      effectSummary: '전공 연구 이벤트 지원 · 지혜 우대',
      stages: [
        AcademyStoryStage(
          title: '연구실 문헌 정리',
          description: '레온하르트 교수가 개인 연구실의 낡은 문헌 정리를 부탁했다.',
          condition: AcademyStageCondition(
            minStats: {StatType.wisdom: 11},
            minRelationships: {'npc_leonhardt': 1},
            minDaysSinceLastStep: 0,
          ),
          durationDays: 3,
          passionCost: 5,
          choices: [
            AcademyStoryChoice(
              id: 'organize_carefully',
              label: '고대 문헌의 연대기까지 꼼꼼히 정리한다',
              resultText: '교수가 크게 기뻐하며 귀중한 기록의 열람을 허락했다.',
              statDeltas: {StatType.intelligence: 0.7, StatType.wisdom: 0.5},
              relationshipTarget: 'npc_leonhardt',
              relationshipDelta: 3,
              codexId: 'npc_leonhardt',
              codexCategory: 'character',
            ),
            AcademyStoryChoice(
              id: 'ask_secret',
              label: '천공의 낙성에 관한 금기 질문을 던진다',
              resultText: '교수는 잠시 말을 아꼈지만 당신의 통찰력을 높이 샀다.',
              statDeltas: {StatType.wisdom: 0.9},
              relationshipTarget: 'npc_leonhardt',
              relationshipDelta: 2,
              codexId: 'history_heavenly_fall',
              codexCategory: 'history',
            ),
          ],
        ),
      ],
    ),
    // --- 전공 (중복 가능) ---
    AcademyStoryTrack(
      id: 'story_promising_warrior',
      title: '검의 재능 — 유망한 전사',
      category: AcademyStoryCategory.major,
      grantTitleId: 'title_promising_warrior',
      grantTitleName: '유망한 전사',
      effectSummary: '전투 공/방 보너스 · 힘/체력 판정 +6%',
      preferredClassId: 'warrior',
      stages: [
        AcademyStoryStage(
          title: '가렌 교관의 특별 대련',
          description: '전직 기사단장 가렌이 당신을 따로 불러 진검에 가까운 모의 대련을 제안했다.',
          condition: AcademyStageCondition(
            minStats: {StatType.strength: 12},
            minDaysSinceLastStep: 0,
          ),
          durationDays: 4,
          passionCost: 7,
          choices: [
            AcademyStoryChoice(
              id: 'brave_duel',
              label: '정면으로 버텨 내며 반격 기회를 노린다',
              resultText: '거친 충격 속에 전사의 감각이 깨어났다!',
              statDeltas: {StatType.strength: 1.0, StatType.vitality: 0.7},
              passionDelta: -4,
              relationshipTarget: 'npc_garen',
              relationshipDelta: 3,
              codexId: 'npc_garen',
              codexCategory: 'character',
            ),
            AcademyStoryChoice(
              id: 'help_injured_rival',
              label: '부상당한 검술부 라이벌을 먼저 부축한다',
              resultText: '기사도를 지킨 태도에 가렌 교관이 깊이 고개를 끄덕였다.',
              statDeltas: {StatType.wisdom: 0.6, StatType.strength: 0.5},
              socialDelta: 1,
              relationshipTarget: 'npc_elena',
              relationshipDelta: 2,
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'story_promising_mage',
      title: '마력의 재능 — 유망한 마법사',
      category: AcademyStoryCategory.major,
      grantTitleId: 'title_promising_mage',
      grantTitleName: '유망한 마법사',
      effectSummary: '전투 공/방 보너스 · 지능 판정 +6%',
      preferredClassId: 'mage',
      stages: [
        AcademyStoryStage(
          title: '마력 폭주 수습',
          description: '마법 시연회 준비 중 동기생의 마력이 갑자기 폭주해 강의실이 흔들린다!',
          condition: AcademyStageCondition(
            minStats: {StatType.intelligence: 12},
            minDaysSinceLastStep: 0,
          ),
          durationDays: 4,
          passionCost: 7,
          choices: [
            AcademyStoryChoice(
              id: 'analyze_circuit',
              label: '술식 구조를 분석해 마력을 안전하게 해체한다',
              resultText: '완벽한 제어력으로 사고를 막아 세리아 교수의 인정을 받았다!',
              statDeltas: {StatType.intelligence: 1.0, StatType.dexterity: 0.6},
              relationshipTarget: 'npc_seria',
              relationshipDelta: 3,
              codexId: 'npc_seria',
              codexCategory: 'character',
            ),
            AcademyStoryChoice(
              id: 'shield_students',
              label: '몸을 날려 보호 결계로 학생들을 감싼다',
              resultText: '팔이 얼얼했지만 모두가 무사했다. 열정이 벅차올랐다.',
              statDeltas: {StatType.vitality: 0.6, StatType.wisdom: 0.7},
              passionDelta: 5,
              socialDelta: 2,
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'story_promising_engineer',
      title: '기계와 연금술 — 유망한 공학자',
      category: AcademyStoryCategory.major,
      grantTitleId: 'title_promising_engineer',
      grantTitleName: '유망한 공학자',
      effectSummary: '전투 공/방 보너스 · 민첩/지능 판정 +6%',
      preferredClassId: 'engineer',
      stages: [
        AcademyStoryStage(
          title: '폭주하는 자동 골렘',
          description: '공학부 전시회용 자동 골렘이 오작동하며 전시장을 휘젓기 시작했다!',
          condition: AcademyStageCondition(
            minStats: {StatType.dexterity: 12},
            minGold: 20,
            minDaysSinceLastStep: 0,
          ),
          durationDays: 4,
          passionCost: 7,
          choices: [
            AcademyStoryChoice(
              id: 'repair_core',
              label: '설계 오류를 찾아내 코어를 재조립한다',
              resultText: '골렘이 순순히 멈추었고 드워넬 교수가 감탄했다!',
              statDeltas: {StatType.intelligence: 0.9, StatType.dexterity: 0.8},
              goldDelta: 20,
              relationshipTarget: 'npc_dwornell',
              relationshipDelta: 3,
              codexId: 'npc_dwornell',
              codexCategory: 'character',
            ),
            AcademyStoryChoice(
              id: 'smash_switch',
              label: '비상 정지 레버로 피해를 최소화한다',
              resultText: '전시품은 조금 망가졌지만 아무도 다치지 않았다.',
              statDeltas: {StatType.dexterity: 0.7},
              socialDelta: 1,
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'story_promising_cleric',
      title: '신앙의 길 — 유망한 성직자',
      category: AcademyStoryCategory.major,
      grantTitleId: 'title_promising_cleric',
      grantTitleName: '유망한 성직자',
      effectSummary: '전투 공/방 보너스 · 정신력 판정 +6%',
      preferredClassId: 'cleric',
      stages: [
        AcademyStoryStage(
          title: '빛을 잃은 성물',
          description: '예배당의 작은 성물이 갑자기 빛을 잃었다. 이사벨 교수가 원인 조사를 요청했다.',
          condition: AcademyStageCondition(
            minStats: {StatType.wisdom: 12},
            minDaysSinceLastStep: 0,
          ),
          durationDays: 4,
          passionCost: 6,
          choices: [
            AcademyStoryChoice(
              id: 'purify_prayer',
              label: '밤새 기도하며 검은 흔적을 정화한다',
              resultText: '성물이 다시 따뜻한 빛을 되찾았고 깊은 평온이 스며들었다.',
              statDeltas: {StatType.wisdom: 1.1, StatType.vitality: 0.5},
              passionDelta: 6,
              relationshipTarget: 'npc_isabel',
              relationshipDelta: 3,
              codexId: 'npc_isabel',
              codexCategory: 'character',
            ),
            AcademyStoryChoice(
              id: 'trace_residue',
              label: '남은 오염의 흔적을 기록해 둔다',
              resultText: '예사롭지 않은 마력 잔재를 찾아내 중요한 단서를 얻었다.',
              statDeltas: {StatType.intelligence: 0.7, StatType.wisdom: 0.5},
              codexId: 'secret_black_constellation',
              codexCategory: 'secret',
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'story_promising_explorer',
      title: '미지의 세계 — 유망한 탐험가',
      category: AcademyStoryCategory.major,
      grantTitleId: 'title_promising_explorer',
      grantTitleName: '유망한 탐험가',
      effectSummary: '전투 방어 보너스 · 유적/탐험 단서 우대',
      stages: [
        AcademyStoryStage(
          title: '지도에 없는 아카데미 구역',
          description: '라일라 교수의 과제 중 옛 지도에도 표시되지 않은 석조 계단을 발견했다.',
          choices: [
            AcademyStoryChoice(
              id: 'map_area',
              label: '꼼꼼히 지도를 작성해 보고서로 제출한다',
              resultText: '라일라 교수가 칭찬하며 숨겨진 탐험 루트를 알려 주었다.',
              statDeltas: {StatType.dexterity: 0.8, StatType.wisdom: 0.5},
              relationshipTarget: 'npc_laila',
              relationshipDelta: 3,
              codexId: 'npc_laila',
              codexCategory: 'character',
            ),
          ],
        ),
      ],
    ),
    // --- 사교 ---
    AcademyStoryTrack(
      id: 'story_social_darling',
      title: '사교계의 총아 — 귀족 연회 입문',
      category: AcademyStoryCategory.social,
      grantTitleId: 'title_social_darling',
      grantTitleName: '사교계의 총아',
      effectSummary: '졸업 후 사기·소매치기 75% 간파 및 역보상!',
      stages: [
        AcademyStoryStage(
          title: '첫 번째 귀족 연회',
          description: '명문가 생도가 건넨 연회 초대장. 가문 간의 눈치 싸움 속에서 어떤 태도를 취할까?',
          condition: AcademyStageCondition(
            minSocialStatus: 1,
            minGold: 25,
            minDaysSinceLastStep: 0,
          ),
          durationDays: 3,
          passionCost: 5,
          choices: [
            AcademyStoryChoice(
              id: 'graceful_mediation',
              label: '예의를 갖추고 두 가문의 미묘한 다툼을 중재한다',
              resultText: '기지 넘치는 화술에 귀족들이 감탄하며 당신을 주목하기 시작했다!',
              statDeltas: {StatType.wisdom: 0.6, StatType.dexterity: 0.4},
              socialDelta: 2,
              passionDelta: 2,
              relationshipTarget: 'npc_kyle',
              relationshipDelta: 3,
              codexId: 'npc_kyle',
              codexCategory: 'character',
            ),
            AcademyStoryChoice(
              id: 'observe_scams',
              label: '사람들의 말투와 거래 습관을 유심히 관찰한다',
              resultText: '귀족 사회의 교묘한 언변과 사기 수법을 단단히 익혔다!',
              statDeltas: {StatType.intelligence: 0.6, StatType.wisdom: 0.6},
              socialDelta: 1,
            ),
          ],
        ),
        AcademyStoryStage(
          title: '졸업 전 마지막 사교회',
          description: '아카데미 최대의 사교회가 열렸다. 당신의 이름이 연회장 곳곳에서 오르내린다.',
          condition: AcademyStageCondition(
            minYear: 2,
            minSocialStatus: 4,
            minGold: 50,
            minRelationships: {'npc_kyle': 3},
            minDaysSinceLastStep: 28,
          ),
          durationDays: 4,
          passionCost: 6,
          choices: [
            AcademyStoryChoice(
              id: 'toast_all',
              label: '귀족과 평민을 가리지 않고 모두와 건배한다',
              resultText: '폭넓은 인맥의 중심에 서며 [사교계의 총아]로 불리게 되었다!',
              socialDelta: 2,
              passionDelta: 8,
              goldDelta: 25,
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'story_popular_student',
      title: '모두의 친구 — 아카데미의 인기인',
      category: AcademyStoryCategory.social,
      grantTitleId: 'title_popular_student',
      grantTitleName: '아카데미의 인기인',
      effectSummary: '모든 인물 호감도 상승량 +1 보너스',
      stages: [
        AcademyStoryStage(
          title: '학과를 넘은 점심 모임',
          description: '검술·마법·공학·신학 생도들이 한 식탁에 모여 시끌벅적한 대화를 나눈다.',
          condition: AcademyStageCondition(
            minRelationships: {'npc_miria': 1},
            minDaysSinceLastStep: 0,
          ),
          durationDays: 3,
          passionCost: 4,
          choices: [
            AcademyStoryChoice(
              id: 'host_gathering',
              label: '서로를 이어 주며 즐거운 자리를 이끈다',
              resultText: '웃음이 끊이지 않으며 모두가 당신을 든든한 친구로 여긴다!',
              passionDelta: 10,
              socialDelta: 1,
              relationshipTarget: 'npc_miria',
              relationshipDelta: 3,
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'story_mediator',
      title: '신뢰받는 중재자',
      category: AcademyStoryCategory.social,
      grantTitleId: 'title_trusted_mediator',
      grantTitleName: '신뢰받는 중재자',
      effectSummary: '지혜·협상 판정 +5%',
      stages: [
        AcademyStoryStage(
          title: '귀족과 평민 생도의 갈등',
          description: '연무장 사용 순서를 두고 귀족 생도와 평민 생도가 금방이라도 싸울 듯 대치한다.',
          choices: [
            AcademyStoryChoice(
              id: 'fair_schedule',
              label: '양쪽이 모두 수긍하는 공동 훈련 시간표를 제안한다',
              resultText: '분위기가 단숨에 가라앉았고 모두가 당신의 중재 능력을 칭찬했다.',
              statDeltas: {StatType.wisdom: 0.8},
              socialDelta: 2,
              passionDelta: 4,
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'story_noble_patron',
      title: '명문가의 인연',
      category: AcademyStoryCategory.social,
      grantTitleId: 'title_noble_patron',
      grantTitleName: '명문가의 인연',
      effectSummary: '귀족 이벤트 우대 · 지위 보너스',
      minYear: 2,
      stages: [
        AcademyStoryStage(
          title: '명문 가문의 사적인 만찬',
          description: '유력 가문의 당주가 당신을 저택 만찬에 초대해 뜻밖의 후원을 제안했다.',
          condition: AcademyStageCondition(
            minYear: 2,
            minSocialStatus: 4,
            minRelationships: {'npc_kyle': 4},
            minDaysSinceLastStep: 0,
          ),
          durationDays: 4,
          passionCost: 6,
          choices: [
            AcademyStoryChoice(
              id: 'accept_patronage',
              label: '가문의 신뢰에 보답하겠다고 약속한다',
              resultText: '가문의 추천장과 넉넉한 장학 지원금을 받았다.',
              goldDelta: 35,
              socialDelta: 2,
            ),
          ],
        ),
      ],
    ),
    // --- 인성 & 특별 ---
    AcademyStoryTrack(
      id: 'story_model_student',
      title: '아카데미의 모범생',
      category: AcademyStoryCategory.character,
      grantTitleId: 'title_model_student',
      grantTitleName: '모범 졸업생',
      effectSummary: '교수 신뢰 · 공공기관 추천 플래그 부여',
      stages: [
        AcademyStoryStage(
          title: '부정행위 목격',
          description: '시험 직전, 옆자리 생도가 예상 답안지를 몰래 숨기는 모습을 보았다.',
          choices: [
            AcademyStoryChoice(
              id: 'report_fair',
              label: '규칙대로 정직하게 감독관에게 알린다',
              resultText: '공정함을 지킨 태도에 교수진이 두터운 신뢰를 보냈다.',
              statDeltas: {StatType.wisdom: 0.6},
              socialDelta: 1,
            ),
            AcademyStoryChoice(
              id: 'warn_privately',
              label: '따로 불러 스스로 내려놓도록 설득한다',
              resultText: '친구는 부끄러워하며 답안지를 찢었고 깊은 감사를 전했다.',
              statDeltas: {StatType.wisdom: 0.5},
              passionDelta: 5,
              socialDelta: 1,
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'story_problem_solver',
      title: '아카데미의 해결사',
      category: AcademyStoryCategory.character,
      grantTitleId: 'title_problem_solver',
      grantTitleName: '아카데미의 해결사',
      effectSummary: '길드 의뢰 신뢰 · 조사 이벤트 우대',
      stages: [
        AcademyStoryStage(
          title: '창고에서 사라진 실습 장비',
          description: '모의전을 앞두고 귀한 마도 장비가 감쪽같이 사라졌다.',
          choices: [
            AcademyStoryChoice(
              id: 'investigate_clues',
              label: '발자국과 창문 흔적을 따라 범인을 찾아낸다',
              resultText: '장비를 무사히 회수하며 아카데미의 해결사로 이름을 알렸다!',
              statDeltas: {StatType.dexterity: 0.6, StatType.intelligence: 0.5},
              goldDelta: 20,
              socialDelta: 1,
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'story_eternal_companion',
      title: '우정의 증표 — 영원한 동료',
      category: AcademyStoryCategory.character,
      grantTitleId: 'title_eternal_companion',
      grantTitleName: '영원한 동료',
      effectSummary: '동기와의 유대 지속 · 후속 재회 우대',
      minYear: 2,
      stages: [
        AcademyStoryStage(
          title: '졸업 후의 약속',
          description: '어두워진 언덕 위에서 가장 친한 동기와 졸업 후의 꿈을 나누었다.',
          condition: AcademyStageCondition(
            minYear: 2,
            minRelationships: {'npc_elena': 4},
            minDaysSinceLastStep: 0,
          ),
          durationDays: 3,
          passionCost: 4,
          choices: [
            AcademyStoryChoice(
              id: 'make_vow',
              label: '어디에 있든 위기 때 달려오겠다고 맹세한다',
              resultText: '서로의 징표를 나누어 가졌고 가슴에 뜨거운 열정이 남았다.',
              passionDelta: 10,
              relationshipTarget: 'npc_elena',
              relationshipDelta: 4,
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'story_indomitable',
      title: '불굴의 의지',
      category: AcademyStoryCategory.character,
      grantTitleId: 'title_indomitable_will',
      grantTitleName: '불굴의 의지',
      effectSummary: '좌절 극복 경험 · 정신력 보너스',
      stages: [
        AcademyStoryStage(
          title: '실패를 딛고 다시 일어서기',
          description: '힘든 실습과 실패의 기억이 마음을 짓누르지만, 다시 도전할 기회가 찾아왔다.',
          choices: [
            AcademyStoryChoice(
              id: 'retry_strong',
              label: '약점을 하나씩 메워 끝까지 재도전한다',
              resultText: '한계를 돌파한 성취감이 단단한 의지로 새겨졌다!',
              statDeltas: {StatType.vitality: 0.6, StatType.wisdom: 0.8},
              passionDelta: 8,
            ),
          ],
        ),
      ],
    ),
    // --- 비밀 & 특별 ---
    AcademyStoryTrack(
      id: 'story_forbidden_book',
      title: '금서의 열람자',
      category: AcademyStoryCategory.secret,
      grantTitleId: 'title_forbidden_reader',
      grantTitleName: '금서의 열람자',
      effectSummary: '고대 지식 및 역사 도감 단서 해금',
      minYear: 2,
      stages: [
        AcademyStoryStage(
          title: '봉인된 서가의 책',
          description: '금서고 구석에서 왕국 건국 이전의 문자가 적힌 책을 발견했다.',
          condition: AcademyStageCondition(
            minYear: 2,
            minStats: {StatType.intelligence: 14},
            minDaysSinceLastStep: 0,
          ),
          durationDays: 4,
          passionCost: 7,
          choices: [
            AcademyStoryChoice(
              id: 'ask_librarian',
              label: '사서에게 정식으로 열람 허가를 구한다',
              resultText: '사서의 감시 아래 귀한 고대 문헌의 핵심을 필사했다.',
              statDeltas: {StatType.intelligence: 0.8, StatType.wisdom: 0.6},
              codexId: 'history_kingdom_founding',
              codexCategory: 'history',
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'story_night_patrol',
      title: '밤의 순찰자',
      category: AcademyStoryCategory.secret,
      grantTitleId: 'title_night_patroller',
      grantTitleName: '밤의 순찰자',
      effectSummary: '민첩·잠입 판정 +6%',
      stages: [
        AcademyStoryStage(
          title: '폐쇄된 강의실의 불빛',
          description: '한밤중 아무도 없어야 할 구관 강의실에 희미한 등불이 흔들린다.',
          choices: [
            AcademyStoryChoice(
              id: 'sneak_and_solve',
              label: '숨을 죽여 지하 통로의 비밀 모임을 확인한다',
              resultText: '금지된 장난을 막고 밤의 아카데미 지리를 완벽히 꿰뚫었다!',
              statDeltas: {StatType.dexterity: 0.9},
              passionDelta: -3,
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'story_forgotten_research',
      title: '사라진 교수의 연구',
      category: AcademyStoryCategory.secret,
      grantTitleId: 'title_forgotten_heir',
      grantTitleName: '잊힌 연구의 계승자',
      effectSummary: '마왕 관련 초기 단서 계승',
      minYear: 2,
      stages: [
        AcademyStoryStage(
          title: '멈춰 선 연구 일지',
          description: '장기 휴직한 교수의 책상 아래에서 검은 마력 반응에 관한 비밀 노트를 찾았다.',
          choices: [
            AcademyStoryChoice(
              id: 'record_research',
              label: '중요한 수식을 조심스럽게 옮겨 적는다',
              resultText: '언젠가 마주할 어둠의 실마리를 손에 넣었다.',
              statDeltas: {StatType.intelligence: 0.9, StatType.wisdom: 0.5},
              codexId: 'item_black_crystal',
              codexCategory: 'item',
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'story_student_council',
      title: '학생회의 중심',
      category: AcademyStoryCategory.special,
      grantTitleId: 'title_student_council',
      grantTitleName: '학생회의 중심',
      effectSummary: '정치·행정 평판 상승',
      stages: [
        AcademyStoryStage(
          title: '학생회 선거 출마',
          description: '예산과 행사를 조율하는 학생회 임원 자리에 당신을 추천하는 목소리가 모인다.',
          condition: AcademyStageCondition(
            minSocialStatus: 2,
            minGold: 20,
            minDaysSinceLastStep: 0,
          ),
          durationDays: 4,
          passionCost: 7,
          choices: [
            AcademyStoryChoice(
              id: 'run_for_council',
              label: '공약을 내걸고 당당히 학생회에 합류한다',
              resultText: '탁월한 운영 감각으로 학교 전체의 신뢰를 얻었다!',
              socialDelta: 2,
              statDeltas: {StatType.wisdom: 0.6, StatType.intelligence: 0.4},
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'story_festival_star',
      title: '축제의 주인공',
      category: AcademyStoryCategory.special,
      grantTitleId: 'title_festival_star',
      grantTitleName: '축제의 주인공',
      effectSummary: '대중 평판 · 사교 열정 관리 우대',
      stages: [
        AcademyStoryStage(
          title: '축제 준비위원회',
          description: '공연과 전시를 책임질 총괄 기획자가 갑작스레 쓰러졌다.',
          choices: [
            AcademyStoryChoice(
              id: 'lead_festival',
              label: '기꺼이 무대 연출과 일정 관리를 맡는다',
              resultText: '역대 최고의 축제로 기록되며 열정과 인기가 치솟았다!',
              passionDelta: 12,
              socialDelta: 2,
              goldDelta: 20,
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'story_hidden_hero',
      title: '아카데미의 숨겨진 영웅',
      category: AcademyStoryCategory.special,
      grantTitleId: 'title_hidden_hero',
      grantTitleName: '아카데미의 숨겨진 영웅',
      effectSummary: '왕실 신뢰 · 고대 유적 단서 획득',
      minYear: 2,
      stages: [
        AcademyStoryStage(
          title: '지하 봉인의 미세한 균열',
          description: '교정 지하에 오래전 설립자가 남긴 마력 결계가 흔들리고 있다.',
          condition: AcademyStageCondition(
            minYear: 2,
            minStats: {StatType.wisdom: 14, StatType.vitality: 13},
            minSocialStatus: 3,
            minDaysSinceLastStep: 0,
          ),
          durationDays: 4,
          passionCost: 8,
          choices: [
            AcademyStoryChoice(
              id: 'restore_seal',
              label: '모두가 잠든 사이 결계를 임시로 복구한다',
              resultText: '아무도 모르게 큰 사고를 막아냈지만, 왕실의 기록엔 이름이 남았다.',
              statDeltas: {StatType.vitality: 0.6, StatType.wisdom: 0.8},
              socialDelta: 2,
              codexId: 'region_north_ruin',
              codexCategory: 'region',
            ),
          ],
        ),
      ],
    ),
    // --- 방학 전용 스토리 8종 ---
    AcademyStoryTrack(
      id: 'vac_summer_trip',
      title: '방학: 첫 번째 여름 여행',
      category: AcademyStoryCategory.vacation,
      grantTitleId: 'title_eternal_companion',
      grantTitleName: '영원한 동료',
      effectSummary: '친구와의 추억 · 열정 회복',
      onlyOnBreak: true,
      stages: [
        AcademyStoryStage(
          title: '친구의 고향 축제 초대장',
          description: '방학을 맞아 동기들이 근교 마을의 여름 축제에 함께 가자고 초대장을 보냈다!',
          choices: [
            AcademyStoryChoice(
              id: 'go_trip',
              label: '즐겁게 따라나서며 추억을 쌓는다',
              resultText: '시원한 바람과 축제의 등불 아래 우정이 한층 깊어졌다!',
              passionDelta: 15,
              relationshipTarget: 'npc_miria',
              relationshipDelta: 3,
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'vac_hometown',
      title: '방학: 고향 방문',
      category: AcademyStoryCategory.vacation,
      grantTitleId: 'title_model_student',
      grantTitleName: '모범 졸업생',
      effectSummary: '열정 크게 회복 · 소량의 지원금',
      onlyOnBreak: true,
      stages: [
        AcademyStoryStage(
          title: '오랜만의 귀향',
          description: '가족과 고향 사람들이 훌쩍 자란 당신을 따뜻하게 맞아 주었다.',
          choices: [
            AcademyStoryChoice(
              id: 'rest_home',
              label: '집밥을 먹으며 푹 쉬고 가족과 이야기한다',
              resultText: '따뜻한 응원 덕분에 지쳤던 열정이 가득 채워졌다.',
              passionDelta: 20,
              goldDelta: 20,
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'vac_guild',
      title: '방학: 모험가 길드 견습',
      category: AcademyStoryCategory.vacation,
      grantTitleId: 'title_problem_solver',
      grantTitleName: '아카데미의 해결사',
      effectSummary: '실전 경험과 골드 획득',
      onlyOnBreak: true,
      stages: [
        AcademyStoryStage(
          title: '초보 의뢰 체험',
          description: '방학 동안 모험가 길드에서 베테랑 아리아와 함께 채집·호위 의뢰를 도왔다.',
          choices: [
            AcademyStoryChoice(
              id: 'guild_work',
              label: '성실히 임무를 완수한다',
              resultText: '보수금과 함께 실전 감각을 크게 끌어올렸다.',
              statDeltas: {StatType.strength: 0.6, StatType.vitality: 0.5},
              goldDelta: 30,
              passionDelta: -4,
              relationshipTarget: 'npc_aria',
              relationshipDelta: 2,
              codexId: 'npc_aria',
              codexCategory: 'character',
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'vac_villa',
      title: '방학: 귀족의 별장 초대',
      category: AcademyStoryCategory.vacation,
      grantTitleId: 'title_noble_patron',
      grantTitleName: '명문가의 인연',
      effectSummary: '사교 인맥 · 지위 상승',
      onlyOnBreak: true,
      stages: [
        AcademyStoryStage(
          title: '호숫가 별장의 연회',
          description: '유력 가문의 여름 별장에서 여러 귀족들과 교류할 기회가 찾아왔다.',
          choices: [
            AcademyStoryChoice(
              id: 'villa_social',
              label: '우아하게 대화하며 인맥을 넓힌다',
              resultText: '귀족들의 호평을 받으며 높은 평판과 선물을 챙겼다.',
              socialDelta: 2,
              goldDelta: 25,
              passionDelta: 5,
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'vac_lab_assist',
      title: '방학: 교수 연구실 보조',
      category: AcademyStoryCategory.vacation,
      grantTitleId: 'title_favorite_disciple',
      grantTitleName: '교수의 수제자',
      effectSummary: '지능 상승 · 연구 수당',
      onlyOnBreak: true,
      stages: [
        AcademyStoryStage(
          title: '방학 연구 프로젝트',
          description: '세리아 교수의 연구실에서 고대 마력 변환식을 정리할 조수를 찾고 있다.',
          choices: [
            AcademyStoryChoice(
              id: 'lab_help',
              label: '조수로 지원해 계산을 돕는다',
              resultText: '어려운 이론을 깨우치며 수당과 신뢰를 얻었다.',
              statDeltas: {StatType.intelligence: 0.9},
              goldDelta: 22,
              passionDelta: -4,
              relationshipTarget: 'npc_seria',
              relationshipDelta: 2,
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'vac_north_expedition',
      title: '방학: 북부 원정 견학',
      category: AcademyStoryCategory.vacation,
      grantTitleId: 'title_promising_explorer',
      grantTitleName: '유망한 탐험가',
      effectSummary: '지역 도감 단서 · 민첩/체력 상승',
      minYear: 2,
      onlyOnBreak: true,
      stages: [
        AcademyStoryStage(
          title: '설원의 경계선',
          description: '프로스트하임 입구까지 이어지는 견학단에 참가해 혹한의 환경을 몸소 체험했다.',
          choices: [
            AcademyStoryChoice(
              id: 'explore_edge',
              label: '지형과 마물의 흔적을 꼼꼼히 기록한다',
              resultText: '생존 능력과 북부 지역 기록을 함께 얻었다.',
              statDeltas: {StatType.vitality: 0.6, StatType.dexterity: 0.6},
              passionDelta: -4,
              codexId: 'region_frostheim',
              codexCategory: 'region',
            ),
          ],
        ),
      ],
    ),
    AcademyStoryTrack(
      id: 'vac_temple_service',
      title: '방학: 대성당 신전 봉사',
      category: AcademyStoryCategory.vacation,
      grantTitleId: 'title_promising_cleric',
      grantTitleName: '유망한 성직자',
      effectSummary: '정신력 상승 · 평판 및 열정 회복',
      onlyOnBreak: true,
      stages: [
        AcademyStoryStage(
          title: '치유소 봉사 활동',
          description: '방학 동안 대성당에서 부상자와 아이들을 돌보는 봉사 활동이 열린다.',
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
    AcademyStoryTrack(
      id: 'vac_workshop',
      title: '방학: 장인 공방 견습',
      category: AcademyStoryCategory.vacation,
      grantTitleId: 'title_promising_engineer',
      grantTitleName: '유망한 공학자',
      effectSummary: '민첩/지능 상승 · 제작 보수',
      onlyOnBreak: true,
      stages: [
        AcademyStoryStage(
          title: '마도 부품 조립',
          description: '수도 유명 공방의 장인 밑에서 짧은 견습 과정을 밟는다.',
          choices: [
            AcademyStoryChoice(
              id: 'craft_parts',
              label: '밤낮으로 부품을 깎고 조립한다',
              resultText: '정교한 손기술과 함께 견습 수당을 받았다.',
              statDeltas: {StatType.dexterity: 0.7, StatType.intelligence: 0.5},
              goldDelta: 24,
              passionDelta: -4,
            ),
          ],
        ),
      ],
    ),
  ];

  /// 현재 해금 조건과 대기 시간을 모두 만족하는 아카데미 스토리 단계 목록(최대 2개)을 반환한다.
  ///
  /// 매주 도배되지 않도록 각 단계의 [AcademyStageCondition]과 쿨다운을 엄격히 검사한다.
  List<({AcademyStoryTrack track, int stageIndex, AcademyStoryStage stage})>
  availableStagesFor(Character character) {
    if (character.academyPhase != AcademyPhase.enrolled) return const [];
    final isBreak = character.academyTerm.isBreak;
    final list =
        <({AcademyStoryTrack track, int stageIndex, AcademyStoryStage stage})>[];

    for (final track in tracks) {
      if (character.academyYear < track.minYear) continue;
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
    return list.take(3).toList();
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

  /// 졸업식 미니 엔딩 평가 (평균 성적, 순위, 획득한 중복 칭호 종합, 작별 인사).
  GraduationEvaluation evaluateGraduation(Character character) {
    final scores = character.reportCards.map((c) => c.totalScore).toList();
    final avg = scores.isEmpty
        ? (character.stats.total * 1.15).clamp(40.0, 96.0)
        : scores.reduce((a, b) => a + b) / scores.length;

    final earnedIds = Set<String>.from(character.academyTitles);
    String rank;
    var bonusGold = 0;
    var bonusSocial = 0;

    if (avg >= 86 || character.isAcademyTopGraduate) {
      rank = '수석 졸업생';
      earnedIds.add('title_valedictorian');
      bonusGold = 50;
      bonusSocial = 2;
    } else if (avg >= 76) {
      rank = '차석 졸업생';
      earnedIds.add('title_salutatorian');
      bonusGold = 25;
      bonusSocial = 1;
    } else if (avg >= 64) {
      rank = '우수 졸업생';
    } else {
      rank = '평범한 졸업생';
    }

    // 친밀도·성적 기반 자동 칭호 보강
    if ((character.relationships.values.where((v) => v >= 4).length) >= 2) {
      earnedIds.add('title_popular_student');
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
