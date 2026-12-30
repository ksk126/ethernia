import 'character.dart';
import 'stats.dart';
import 'trait.dart';

/// 도감 카테고리 (구상안 10.2).
enum CodexCategory {
  character('character', '인물'),
  monster('monster', '몬스터'),
  item('item', '아이템'),
  region('region', '지역'),
  history('history', '역사'),
  secret('secret', '비밀');

  const CodexCategory(this.id, this.label);

  final String id;
  final String label;

  static CodexCategory fromId(String id) {
    return CodexCategory.values.firstWhere(
      (category) => category.id == id,
      orElse: () => CodexCategory.secret,
    );
  }
}

/// 도감 항목 (구상안 10.3, 15.4).
class CodexEntry {
  CodexEntry({
    required this.entryId,
    required this.category,
    required this.discoveredLevel,
    this.firstDiscoveredBy,
    List<String> discoveryHistory = const [],
  }) : discoveryHistory = List.unmodifiable(discoveryHistory);

  factory CodexEntry.fromJson(Map<String, dynamic> json) {
    final rawHistory = json['discoveryHistory'] as List<dynamic>? ?? const [];
    return CodexEntry(
      entryId: json['entryId'] as String,
      category: CodexCategory.fromId(json['category'] as String),
      discoveredLevel: json['discoveredLevel'] as int,
      firstDiscoveredBy: json['firstDiscoveredBy'] as String?,
      discoveryHistory: rawHistory.map((item) => item.toString()).toList(),
    );
  }

  final String entryId;
  final CodexCategory category;
  final int discoveredLevel;
  final String? firstDiscoveredBy;
  final List<String> discoveryHistory;

  Map<String, dynamic> toJson() {
    return {
      'entryId': entryId,
      'category': category.id,
      'discoveredLevel': discoveredLevel,
      'firstDiscoveredBy': firstDiscoveredBy,
      'discoveryHistory': discoveryHistory,
    };
  }
}

/// 환생 이력 및 특전 기록 (구상안 12.3, 15.4).
///
/// 환생 특전은 다음 인생에만 적용되며 영구 중첩되지 않는다.
class ReincarnationRecord {
  const ReincarnationRecord({
    required this.previousCharacterId,
    required this.selectedBonusStat,
    required this.bonusValue,
    required this.resourceCost,
    required this.adRewardFlag,
  });

  factory ReincarnationRecord.fromJson(Map<String, dynamic> json) {
    return ReincarnationRecord(
      previousCharacterId: json['previousCharacterId'] as String,
      selectedBonusStat: StatType.fromId(json['selectedBonusStat'] as String),
      bonusValue: (json['bonusValue'] as num).toDouble(),
      resourceCost: json['resourceCost'] as int? ?? 0,
      adRewardFlag: json['adRewardFlag'] as bool? ?? false,
    );
  }

  final String previousCharacterId;
  final StatType selectedBonusStat;
  final double bonusValue;
  final int resourceCost;
  final bool adRewardFlag;

  Map<String, dynamic> toJson() {
    return {
      'previousCharacterId': previousCharacterId,
      'selectedBonusStat': selectedBonusStat.id,
      'bonusValue': bonusValue,
      'resourceCost': resourceCost,
      'adRewardFlag': adRewardFlag,
    };
  }
}

/// 계정 환경 설정.
class AccountSettings {
  const AccountSettings({
    this.skipAcademyTutorial = false,
  });

  factory AccountSettings.fromJson(Map<String, dynamic> json) {
    return AccountSettings(
      skipAcademyTutorial: json['skipAcademyTutorial'] as bool? ?? false,
    );
  }

  final bool skipAcademyTutorial;

  AccountSettings copyWith({bool? skipAcademyTutorial}) {
    return AccountSettings(
      skipAcademyTutorial: skipAcademyTutorial ?? this.skipAcademyTutorial,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'skipAcademyTutorial': skipAcademyTutorial,
    };
  }
}

/// 계정 단위 메타 진행 데이터 (구상안 3.2, 15.4).
///
/// 개별 캐릭터(런) 데이터와 분리 저장하며, 인생이 끝나도 유지된다.
class AccountProgress {
  AccountProgress({
    Map<String, CodexEntry> codex = const {},
    Set<String> rewardedCodexIds = const {},
    Set<String> unlockedStoryFlags = const {},
    Set<String> unlockedEndings = const {},
    List<Character> archive = const [],
    List<ReincarnationRecord> reincarnationHistory = const [],
    this.activeReincarnationBonus,
    Map<StatType, double> permanentStatBonuses = const {},
    Map<String, int> shopUpgradeLevels = const {},
    Set<TraitRarity> unlockedTraitRarities = const {TraitRarity.common},
    this.reincarnationLevel = 0,
    this.hasPendingTopGraduatePerk = false,
    this.reincarnationCurrency = 0,
    this.totalRuns = 0,
    this.settings = const AccountSettings(),
  }) : codex = Map.unmodifiable(codex),
       rewardedCodexIds = Set.unmodifiable(rewardedCodexIds),
       unlockedStoryFlags = Set.unmodifiable(unlockedStoryFlags),
       unlockedEndings = Set.unmodifiable(unlockedEndings),
       archive = List.unmodifiable(archive),
       reincarnationHistory = List.unmodifiable(reincarnationHistory),
       permanentStatBonuses = Map.unmodifiable(permanentStatBonuses),
       shopUpgradeLevels = Map.unmodifiable(shopUpgradeLevels),
       unlockedTraitRarities = Set.unmodifiable({
         TraitRarity.common,
         ...unlockedTraitRarities,
       });

  factory AccountProgress.initial() => AccountProgress();

  factory AccountProgress.fromJson(Map<String, dynamic> json) {
    final rawCodex = json['codex'] as Map<String, dynamic>? ?? const {};
    final rawRewardedCodex =
        json['rewardedCodexIds'] as List<dynamic>? ?? const [];
    final rawFlags = json['unlockedStoryFlags'] as List<dynamic>? ?? const [];
    final rawEndings = json['unlockedEndings'] as List<dynamic>? ?? const [];
    final rawArchive = json['archive'] as List<dynamic>? ?? const [];
    final rawReincarnationHistory =
        json['reincarnationHistory'] as List<dynamic>? ?? const [];
    final rawActiveBonus =
        json['activeReincarnationBonus'] as Map<String, dynamic>?;
    final rawPermanentBonuses =
        json['permanentStatBonuses'] as Map<String, dynamic>? ?? const {};
    final rawShopLevels =
        json['shopUpgradeLevels'] as Map<String, dynamic>? ?? const {};
    final rawUnlockedRarities =
        json['unlockedTraitRarities'] as List<dynamic>? ?? const [];
    final rawSettings = json['settings'] as Map<String, dynamic>?;

    final parsedRarities = rawUnlockedRarities
        .map((item) => TraitRarity.fromId(item.toString()))
        .toSet()
      ..add(TraitRarity.common);

    return AccountProgress(
      codex: rawCodex.map(
        (key, value) => MapEntry(
          key,
          CodexEntry.fromJson(value as Map<String, dynamic>),
        ),
      ),
      rewardedCodexIds: rawRewardedCodex.map((item) => item.toString()).toSet(),
      unlockedStoryFlags: rawFlags.map((item) => item.toString()).toSet(),
      unlockedEndings: rawEndings.map((item) => item.toString()).toSet(),
      archive: rawArchive
          .map((item) => Character.fromJson(item as Map<String, dynamic>))
          .toList(),
      reincarnationHistory: rawReincarnationHistory
          .map(
            (item) =>
                ReincarnationRecord.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      activeReincarnationBonus: rawActiveBonus == null
          ? null
          : ReincarnationRecord.fromJson(rawActiveBonus),
      permanentStatBonuses: rawPermanentBonuses.map(
        (key, value) => MapEntry(StatType.fromId(key), (value as num).toDouble()),
      ),
      shopUpgradeLevels: rawShopLevels.map(
        (key, value) => MapEntry(key, (value as num).toInt()),
      ),
      unlockedTraitRarities: parsedRarities,
      reincarnationLevel: json['reincarnationLevel'] as int? ?? 0,
      hasPendingTopGraduatePerk:
          json['hasPendingTopGraduatePerk'] as bool? ?? false,
      reincarnationCurrency: json['reincarnationCurrency'] as int? ?? 0,
      totalRuns: json['totalRuns'] as int? ?? 0,
      settings: rawSettings == null
          ? const AccountSettings()
          : AccountSettings.fromJson(rawSettings),
    );
  }

  final Map<String, CodexEntry> codex;

  /// 완성(최대 단계 도달) 보상을 이미 수령한 도감 항목 ID 목록.
  final Set<String> rewardedCodexIds;
  final Set<String> unlockedStoryFlags;
  final Set<String> unlockedEndings;
  final List<Character> archive;
  final List<ReincarnationRecord> reincarnationHistory;

  /// 직전 환생 선택 기록(호환용).
  final ReincarnationRecord? activeReincarnationBonus;

  /// 환생을 거듭하며 영구 누적되는 로그라이크 능력치 보너스.
  final Map<StatType, double> permanentStatBonuses;

  /// 환생 상점에서 영구 구매한 업그레이드별 레벨.
  final Map<String, int> shopUpgradeLevels;

  /// 캐릭터 생성 시 무작위 특성 풀에 포함되는 해금 등급 (기본: 일반만).
  final Set<TraitRarity> unlockedTraitRarities;

  /// 누적 환생 횟수 (레벨당 최대 HP 상승).
  final int reincarnationLevel;

  /// 수석 졸업 후 다음 새 인생에 1회 적용되는 특전 여부 (비누적).
  final bool hasPendingTopGraduatePerk;
  final int reincarnationCurrency;
  final int totalRuns;
  final AccountSettings settings;

  AccountProgress copyWith({
    Map<String, CodexEntry>? codex,
    Set<String>? rewardedCodexIds,
    Set<String>? unlockedStoryFlags,
    Set<String>? unlockedEndings,
    List<Character>? archive,
    List<ReincarnationRecord>? reincarnationHistory,
    ReincarnationRecord? activeReincarnationBonus,
    bool clearActiveReincarnationBonus = false,
    Map<StatType, double>? permanentStatBonuses,
    Map<String, int>? shopUpgradeLevels,
    Set<TraitRarity>? unlockedTraitRarities,
    int? reincarnationLevel,
    bool? hasPendingTopGraduatePerk,
    int? reincarnationCurrency,
    int? totalRuns,
    AccountSettings? settings,
  }) {
    return AccountProgress(
      codex: codex ?? this.codex,
      rewardedCodexIds: rewardedCodexIds ?? this.rewardedCodexIds,
      unlockedStoryFlags: unlockedStoryFlags ?? this.unlockedStoryFlags,
      unlockedEndings: unlockedEndings ?? this.unlockedEndings,
      archive: archive ?? this.archive,
      reincarnationHistory: reincarnationHistory ?? this.reincarnationHistory,
      activeReincarnationBonus: clearActiveReincarnationBonus
          ? null
          : (activeReincarnationBonus ?? this.activeReincarnationBonus),
      permanentStatBonuses:
          permanentStatBonuses ?? this.permanentStatBonuses,
      shopUpgradeLevels: shopUpgradeLevels ?? this.shopUpgradeLevels,
      unlockedTraitRarities:
          unlockedTraitRarities ?? this.unlockedTraitRarities,
      reincarnationLevel: reincarnationLevel ?? this.reincarnationLevel,
      hasPendingTopGraduatePerk:
          hasPendingTopGraduatePerk ?? this.hasPendingTopGraduatePerk,
      reincarnationCurrency:
          reincarnationCurrency ?? this.reincarnationCurrency,
      totalRuns: totalRuns ?? this.totalRuns,
      settings: settings ?? this.settings,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'codex': codex.map((key, value) => MapEntry(key, value.toJson())),
      'rewardedCodexIds': rewardedCodexIds.toList(),
      'unlockedStoryFlags': unlockedStoryFlags.toList(),
      'unlockedEndings': unlockedEndings.toList(),
      'archive': archive.map((character) => character.toJson()).toList(),
      'reincarnationHistory': reincarnationHistory
          .map((record) => record.toJson())
          .toList(),
      'activeReincarnationBonus': activeReincarnationBonus?.toJson(),
      'permanentStatBonuses': permanentStatBonuses.map(
        (key, value) => MapEntry(key.id, value),
      ),
      'shopUpgradeLevels': shopUpgradeLevels,
      'unlockedTraitRarities':
          unlockedTraitRarities.map((rarity) => rarity.id).toList(),
      'reincarnationLevel': reincarnationLevel,
      'hasPendingTopGraduatePerk': hasPendingTopGraduatePerk,
      'reincarnationCurrency': reincarnationCurrency,
      'totalRuns': totalRuns,
      'settings': settings.toJson(),
    };
  }
}
