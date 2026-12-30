import 'dart:math';

import '../config/game_config.dart';
import '../models/character.dart';
import '../models/chronicle_entry.dart';
import '../models/stats.dart';

/// 직업별 전직 경로 정의.
class JobPromotionPath {
  const JobPromotionPath({
    required this.baseClassId,
    required this.promotedClassId,
    required this.promotedClassName,
    required this.questId,
    required this.questTitle,
    required this.mentorName,
    required this.primaryStat,
    required this.introText,
    required this.completionText,
    required this.bonusSummary,
  });

  final String baseClassId;
  final String promotedClassId;
  final String promotedClassName;
  final String questId;
  final String questTitle;
  final String mentorName;
  final StatType primaryStat;
  final String introText;
  final String completionText;
  final String bonusSummary;
}

/// 전직 조건·필수 퀘스트 시작·완료를 담당하는 순수 도메인 서비스.
class JobAdvancementService {
  const JobAdvancementService();

  static const List<JobPromotionPath> paths = [
    JobPromotionPath(
      baseClassId: 'warrior',
      promotedClassId: 'kingdom_knight',
      promotedClassName: '왕국 기사',
      questId: 'promo_warrior_knight',
      questTitle: '강철의 서약',
      mentorName: '왕국 수석 기사 바르도',
      primaryStat: StatType.strength,
      introText:
          '갑옷 차림의 노기사가 당신의 앞을 막아섰다. "자네에게서 전장의 기운이 느껴진다. '
          '왕국 기사로 서임받으려면 더 혹독한 수련으로 힘(STR)을 증명해 오너라. 거절은 허용하지 않는다."',
      completionText:
          '바르도가 당신의 어깨에 검을 얹었다. "충분히 증명했다. 오늘부로 그대는 왕국 기사다!"',
      bonusSummary: '전투 공격 계수 +0.25 · 방어 계수 +0.20',
    ),
    JobPromotionPath(
      baseClassId: 'mage',
      promotedClassId: 'arch_scholar',
      promotedClassName: '대마도사',
      questId: 'promo_mage_arch',
      questTitle: '비전의 각성',
      mentorName: '마탑 서기관 세레니아',
      primaryStat: StatType.intelligence,
      introText:
          '은빛 로브의 마법사가 붉은 인장을 내밀었다. "마탑이 자네를 주목하고 있다. '
          '대마도사의 자격을 얻기 위해 지능(INT)을 한계까지 끌어올려 돌아오게. 물러설 길은 없다."',
      completionText:
          '세레니아가 빛나는 마법진을 완성했다. "훌륭하다. 이제 마탑의 대마도사 칭호를 수여하노라."',
      bonusSummary: '전투 공격 계수 +0.28 · 방어 계수 +0.15',
    ),
    JobPromotionPath(
      baseClassId: 'engineer',
      promotedClassId: 'master_artificer',
      promotedClassName: '마도 공학장',
      questId: 'promo_engineer_artificer',
      questTitle: '태엽의 증표',
      mentorName: '수석 기술자 헥터',
      primaryStat: StatType.dexterity,
      introText:
          '그을음 묻은 작업복의 장인이 설계도를 펼쳤다. "보통 솜씨로는 이 마도 장치를 다룰 수 없지. '
          '손끝의 정교함(DEX)을 극한까지 갈고닦아 오게. 이건 선택이 아니라 의무다."',
      completionText:
          '헥터가 정밀한 마도 회로를 바라보며 환호했다. "완벽해! 이제 자네가 왕국의 마도 공학장이다."',
      bonusSummary: '전투 공격 계수 +0.24 · 방어 계수 +0.22',
    ),
    JobPromotionPath(
      baseClassId: 'cleric',
      promotedClassId: 'high_priest',
      promotedClassName: '대사제',
      questId: 'promo_cleric_high_priest',
      questTitle: '성역의 부름',
      mentorName: '대성당 주교 요한',
      primaryStat: StatType.wisdom,
      introText:
          '고요한 종소리와 함께 주교가 성서를 펼쳐 보였다. "어둠이 짙어지는 시대에 신앙의 기둥이 필요하다. '
          '기도와 시련으로 정신력(WIS)을 단련해 오너라. 부름을 외면할 수는 없느니라."',
      completionText:
          '주교가 당신의 이마에 성흔을 새겼다. "신께서 그대의 의지를 인정하셨다. 대사제로 축복하노라."',
      bonusSummary: '전투 공격 계수 +0.22 · 방어 계수 +0.25',
    ),
  ];

  JobPromotionPath? pathForClass(String baseClassId) {
    for (final path in paths) {
      if (path.baseClassId == baseClassId) return path;
    }
    return null;
  }

  String promotedTitleFor(String? promotedClassId) {
    if (promotedClassId == null) return '';
    for (final path in paths) {
      if (path.promotedClassId == promotedClassId) {
        return path.promotedClassName;
      }
    }
    return promotedClassId;
  }

  /// 필수 전직 시작 이벤트가 발생해야 하는지 판정한다.
  bool shouldStartPromotionQuest(Character character) {
    if (character.academyPhase != AcademyPhase.graduated) return false;
    if (character.promotedClassId != null) return false;
    if (character.activePromotionQuestId != null) return false;
    if (character.age < GameConfig.promotionMinAge) return false;
    final path = pathForClass(character.classId);
    if (path == null) return false;
    return character.stats.getValue(path.primaryStat) >=
        GameConfig.promotionTriggerStatThreshold;
  }

  /// 거부 불가능한 필수 전직 퀘스트를 시작한다.
  Character startPromotionQuest(Character character, {DateTime? timestamp}) {
    final path = pathForClass(character.classId);
    if (path == null) return character;
    final current = character.stats.getValue(path.primaryStat);
    final target = max(
      GameConfig.promotionMinimumTargetStat,
      (current + GameConfig.promotionStatGainRequired).ceilToDouble(),
    );
    final now = timestamp ?? DateTime.now().toUtc();
    return character.copyWith(
      activePromotionQuestId: path.questId,
      promotionStartedDayCount: character.totalDaysElapsed,
      promotionTargetStatValue: target,
      chronicle: [
        ...character.chronicle,
        ChronicleEntry(
          age: character.age,
          eventId: path.questId,
          narrativeText:
              '${path.mentorName}에게서 필수 전직 임무 [${path.questTitle}]를 받았다 '
              '(목표: ${path.primaryStat.label} ${target.toStringAsFixed(0)} 이상, '
              '최소 ${GameConfig.promotionMinQuestDays}일 수행).',
          timestamp: now,
        ),
      ],
    );
  }

  /// 전직 임무 완료 조건(목표 능력치 + 최소 기간)을 모두 만족했는지 확인한다.
  bool isReadyToCompletePromotion(Character character) {
    if (character.promotedClassId != null) return false;
    if (character.activePromotionQuestId == null) return false;
    final path = pathForClass(character.classId);
    if (path == null) return false;
    final target = character.promotionTargetStatValue ?? 999.0;
    final started = character.promotionStartedDayCount ?? character.totalDaysElapsed;
    final elapsedDays = character.totalDaysElapsed - started;
    return character.stats.getValue(path.primaryStat) + 1e-9 >= target &&
        elapsedDays >= GameConfig.promotionMinQuestDays;
  }

  /// 전직 완료 처리 및 상위 직업 부여.
  Character completePromotion(Character character, {DateTime? timestamp}) {
    final path = pathForClass(character.classId);
    if (path == null) return character;
    final now = timestamp ?? DateTime.now().toUtc();
    return character.copyWith(
      promotedClassId: path.promotedClassId,
      clearActivePromotionQuest: true,
      socialStatus: character.socialStatus + 2,
      stats: character.stats.addDelta(path.primaryStat, 1.5),
      flags: {...character.flags, 'promoted_${path.promotedClassId}'},
      chronicle: [
        ...character.chronicle,
        ChronicleEntry(
          age: character.age,
          eventId: '${path.questId}_complete',
          narrativeText:
              '전직 임무 [${path.questTitle}]를 완수하여 [${path.promotedClassName}]으로 전직했다!',
          timestamp: now,
        ),
      ],
    );
  }

  /// UI 배너용 현재 전직 진행률 텍스트.
  String describeQuestProgress(Character character) {
    if (character.promotedClassId != null) {
      return '전직 완료: ${promotedTitleFor(character.promotedClassId)}';
    }
    final path = pathForClass(character.classId);
    if (path == null || character.activePromotionQuestId == null) {
      return '';
    }
    final current = character.stats.getValue(path.primaryStat);
    final target = character.promotionTargetStatValue ?? 0;
    final started =
        character.promotionStartedDayCount ?? character.totalDaysElapsed;
    final elapsed = (character.totalDaysElapsed - started).clamp(0, 9999);
    return '전직 임무 [${path.questTitle}]: '
        '${path.primaryStat.shortLabel} ${current.toStringAsFixed(1)}/${target.toStringAsFixed(0)} · '
        '수행 $elapsed/${GameConfig.promotionMinQuestDays}일';
  }
}
