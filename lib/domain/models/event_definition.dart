import 'character.dart';
import 'stats.dart';

/// 이벤트 카테고리 (구상안 6.4).
enum EventCategory {
  daily('daily', '일상'),
  growth('growth', '성장'),
  adventure('adventure', '모험'),
  special('special', '특수'),
  crisis('crisis', '위기'),
  aging('aging', '노화');

  const EventCategory(this.id, this.label);

  final String id;
  final String label;

  static EventCategory fromId(String id) {
    return EventCategory.values.firstWhere(
      (category) => category.id == id,
      orElse: () => EventCategory.daily,
    );
  }
}

/// 이벤트 발생 조건 (구상안 6.5).
class EventConditions {
  EventConditions({
    List<String> races = const [],
    List<String> classes = const [],
    List<String> traits = const [],
    Map<StatType, double> minStats = const {},
    List<String> requiredFlags = const [],
    List<String> excludedFlags = const [],
    this.academyPhase,
    this.minGold,
    this.minSocialStatus,
    this.minCodexCount,
    this.minStatSum,
    this.minYearsSinceLastStep,
    this.minRuns,
    List<String> requiredItems = const [],
    Map<String, int> minRelationships = const {},
    Map<StatType, double> minRouteStatGains = const {},
  }) : races = List.unmodifiable(races),
       classes = List.unmodifiable(classes),
       traits = List.unmodifiable(traits),
       minStats = Map.unmodifiable(minStats),
       requiredFlags = List.unmodifiable(requiredFlags),
       excludedFlags = List.unmodifiable(excludedFlags),
       requiredItems = List.unmodifiable(requiredItems),
       minRelationships = Map.unmodifiable(minRelationships),
       minRouteStatGains = Map.unmodifiable(minRouteStatGains);

  factory EventConditions.fromJson(Map<String, dynamic>? json) {
    if (json == null) return EventConditions();
    final rawMinStats = json['min_stats'] as Map<String, dynamic>? ?? const {};
    final rawMinRels =
        json['min_relationships'] as Map<String, dynamic>? ?? const {};
    final rawGains =
        json['min_route_stat_gains'] as Map<String, dynamic>? ?? const {};
    return EventConditions(
      races: _stringList(json['races']),
      classes: _stringList(json['classes']),
      traits: _stringList(json['traits']),
      minStats: rawMinStats.map(
        (key, value) => MapEntry(StatType.fromId(key), (value as num).toDouble()),
      ),
      requiredFlags: _stringList(json['required_flags']),
      excludedFlags: _stringList(json['excluded_flags']),
      academyPhase: json['academy_phase'] == null
          ? null
          : AcademyPhase.fromId(json['academy_phase'] as String),
      minGold: (json['min_gold'] as num?)?.toInt(),
      minSocialStatus: (json['min_social_status'] as num?)?.toInt(),
      minCodexCount: (json['min_codex_count'] as num?)?.toInt(),
      minStatSum: (json['min_stat_sum'] as num?)?.toDouble(),
      minYearsSinceLastStep: (json['min_years_since_last_step'] as num?)?.toInt(),
      minRuns: (json['min_runs'] as num?)?.toInt(),
      requiredItems: _stringList(json['required_items']),
      minRelationships: rawMinRels.map(
        (key, value) => MapEntry(key, (value as num).toInt()),
      ),
      minRouteStatGains: rawGains.map(
        (key, value) => MapEntry(StatType.fromId(key), (value as num).toDouble()),
      ),
    );
  }

  final List<String> races;
  final List<String> classes;
  final List<String> traits;
  final Map<StatType, double> minStats;
  final List<String> requiredFlags;
  final List<String> excludedFlags;
  final AcademyPhase? academyPhase;
  final int? minGold;
  final int? minSocialStatus;
  final int? minCodexCount;
  final double? minStatSum;
  final int? minYearsSinceLastStep;
  final int? minRuns;
  final List<String> requiredItems;
  final Map<String, int> minRelationships;
  final Map<StatType, double> minRouteStatGains;
}

/// 선택지 판정 조건 (구상안 6.5).
class EventCheck {
  EventCheck({
    required this.stat,
    required this.threshold,
    Map<String, double> traitBonuses = const {},
    this.baseSuccessChance = 0.5,
  }) : traitBonuses = Map.unmodifiable(traitBonuses);

  factory EventCheck.fromJson(Map<String, dynamic> json) {
    final rawBonuses =
        json['trait_bonuses'] as Map<String, dynamic>? ?? const {};
    return EventCheck(
      stat: StatType.fromId(json['stat'] as String),
      threshold: (json['threshold'] as num).toDouble(),
      traitBonuses: rawBonuses.map(
        (key, value) => MapEntry(key, (value as num).toDouble()),
      ),
      baseSuccessChance:
          (json['base_success_chance'] as num?)?.toDouble() ?? 0.5,
    );
  }

  final StatType stat;
  final double threshold;
  final Map<String, double> traitBonuses;
  final double baseSuccessChance;
}

/// 명시적 이벤트 효과 타입 (구상안 15.5 + 특수 루트 제어).
enum EventEffectType {
  statDelta('stat_delta'),
  goldDelta('gold_delta'),
  socialStatusDelta('social_status_delta'),
  passionDelta('passion_delta'),
  itemAdd('item_add'),
  relationshipChange('relationship_change'),
  flagSet('flag_set'),
  codexUnlock('codex_unlock'),
  endingTrigger('ending_trigger'),
  retireTrigger('retire_trigger'),
  deathTrigger('death_trigger'),
  routeStart('route_start'),
  routeComplete('route_complete'),
  routeFail('route_fail');

  const EventEffectType(this.id);

  final String id;

  static EventEffectType fromId(String id) {
    return EventEffectType.values.firstWhere(
      (type) => type.id == id,
      orElse: () => throw ArgumentError.value(id, 'id', 'Unknown effect type'),
    );
  }
}

/// 이벤트 결과로 적용되는 단일 효과.
class EventEffect {
  const EventEffect({
    required this.type,
    required this.target,
    this.value = 0,
    this.meta,
  });

  factory EventEffect.fromJson(Map<String, dynamic> json) {
    return EventEffect(
      type: EventEffectType.fromId(json['type'] as String),
      target: json['target'] as String,
      value: (json['value'] as num?)?.toDouble() ?? 0,
      meta: json['meta'] as String?,
    );
  }

  final EventEffectType type;
  final String target;
  final double value;
  final String? meta;
}

/// 선택지 판정 결과 정의.
class EventOutcome {
  EventOutcome({
    required this.outcomeId,
    required this.resultText,
    this.chronicleText,
    List<EventEffect> effects = const [],
    List<String> followUpEventIds = const [],
  }) : effects = List.unmodifiable(effects),
       followUpEventIds = List.unmodifiable(followUpEventIds);

  factory EventOutcome.fromJson(Map<String, dynamic> json) {
    final rawEffects = json['effects'] as List<dynamic>? ?? const [];
    return EventOutcome(
      outcomeId: json['outcome_id'] as String,
      resultText: json['result_text'] as String,
      chronicleText: json['chronicle_text'] as String?,
      effects: rawEffects
          .map(
            (item) =>
                EventEffect.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList(),
      followUpEventIds: _stringList(json['follow_up_event_ids']),
    );
  }

  final String outcomeId;
  final String resultText;
  final String? chronicleText;
  final List<EventEffect> effects;
  final List<String> followUpEventIds;
}

/// 능력치·관계·플래그 조건에 따라 같은 선택지에서 갈라지는 다중 결과 항목.
class ConditionalOutcome {
  ConditionalOutcome({
    required this.outcome,
    this.weight = 10,
    Map<StatType, double> minStats = const {},
    Map<StatType, double> maxStats = const {},
    Map<String, int> minRelationships = const {},
    Map<String, int> maxRelationships = const {},
    this.minSocialStatus,
    this.maxSocialStatus,
    List<String> requiredFlags = const [],
    List<String> excludedFlags = const [],
  }) : minStats = Map.unmodifiable(minStats),
       maxStats = Map.unmodifiable(maxStats),
       minRelationships = Map.unmodifiable(minRelationships),
       maxRelationships = Map.unmodifiable(maxRelationships),
       requiredFlags = List.unmodifiable(requiredFlags),
       excludedFlags = List.unmodifiable(excludedFlags);

  factory ConditionalOutcome.fromJson(Map<String, dynamic> json) {
    final rawMinStats = json['min_stats'] as Map<String, dynamic>? ?? const {};
    final rawMaxStats = json['max_stats'] as Map<String, dynamic>? ?? const {};
    final rawMinRels =
        json['min_relationships'] as Map<String, dynamic>? ?? const {};
    final rawMaxRels =
        json['max_relationships'] as Map<String, dynamic>? ?? const {};
    return ConditionalOutcome(
      outcome: EventOutcome.fromJson(
        Map<String, dynamic>.from(json['outcome'] as Map),
      ),
      weight: (json['weight'] as num?)?.toInt() ?? 10,
      minStats: rawMinStats.map(
        (k, v) => MapEntry(StatType.fromId(k), (v as num).toDouble()),
      ),
      maxStats: rawMaxStats.map(
        (k, v) => MapEntry(StatType.fromId(k), (v as num).toDouble()),
      ),
      minRelationships: rawMinRels.map(
        (k, v) => MapEntry(k, (v as num).toInt()),
      ),
      maxRelationships: rawMaxRels.map(
        (k, v) => MapEntry(k, (v as num).toInt()),
      ),
      minSocialStatus: (json['min_social_status'] as num?)?.toInt(),
      maxSocialStatus: (json['max_social_status'] as num?)?.toInt(),
      requiredFlags: _stringList(json['required_flags']),
      excludedFlags: _stringList(json['excluded_flags']),
    );
  }

  final EventOutcome outcome;
  final int weight;
  final Map<StatType, double> minStats;
  final Map<StatType, double> maxStats;
  final Map<String, int> minRelationships;
  final Map<String, int> maxRelationships;
  final int? minSocialStatus;
  final int? maxSocialStatus;
  final List<String> requiredFlags;
  final List<String> excludedFlags;

  bool matches(Character character) {
    for (final entry in minStats.entries) {
      if (character.stats.getValue(entry.key) < entry.value) return false;
    }
    for (final entry in maxStats.entries) {
      if (character.stats.getValue(entry.key) > entry.value) return false;
    }
    for (final entry in minRelationships.entries) {
      if ((character.relationships[entry.key] ?? 0) < entry.value) return false;
    }
    for (final entry in maxRelationships.entries) {
      if ((character.relationships[entry.key] ?? 0) > entry.value) return false;
    }
    if (minSocialStatus != null && character.socialStatus < minSocialStatus!) {
      return false;
    }
    if (maxSocialStatus != null && character.socialStatus > maxSocialStatus!) {
      return false;
    }
    if (!requiredFlags.every(character.flags.contains)) return false;
    if (excludedFlags.any(character.flags.contains)) return false;
    return true;
  }
}

/// 이벤트 선택지 정의.
class EventChoice {
  EventChoice({
    required this.choiceId,
    required this.label,
    this.description,
    this.check,
    this.monsterId,
    this.minGold,
    required this.successOutcome,
    this.failureOutcome,
    List<ConditionalOutcome> outcomeVariants = const [],
  }) : outcomeVariants = List.unmodifiable(outcomeVariants);

  factory EventChoice.fromJson(Map<String, dynamic> json) {
    final rawCheck = json['checks'] as Map<String, dynamic>?;
    final rawOutcomes = json['outcomes'] as Map<String, dynamic>;
    final successJson = Map<String, dynamic>.from(
      (rawOutcomes['success'] ?? rawOutcomes['default']) as Map,
    );
    final rawFailure = rawOutcomes['failure'];
    final rawVariants = json['outcome_variants'] as List<dynamic>? ?? const [];
    return EventChoice(
      choiceId: json['choice_id'] as String,
      label: json['label'] as String,
      description: json['description'] as String?,
      check: rawCheck == null ? null : EventCheck.fromJson(rawCheck),
      monsterId: json['monster_id'] as String?,
      minGold: (json['min_gold'] as num?)?.toInt(),
      successOutcome: EventOutcome.fromJson(successJson),
      failureOutcome: rawFailure == null
          ? null
          : EventOutcome.fromJson(Map<String, dynamic>.from(rawFailure as Map)),
      outcomeVariants: rawVariants
          .map(
            (item) => ConditionalOutcome.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
    );
  }

  final String choiceId;
  final String label;
  final String? description;
  final EventCheck? check;
  final String? monsterId;
  final int? minGold;
  final EventOutcome successOutcome;
  final EventOutcome? failureOutcome;
  final List<ConditionalOutcome> outcomeVariants;
}

/// 구상안 6.5 공통 구조를 따르는 이벤트 정의 모델.
class EventDefinition {
  EventDefinition({
    required this.eventId,
    required this.title,
    required this.description,
    required this.category,
    required this.yearMin,
    required this.yearMax,
    required this.conditions,
    required this.weight,
    required this.deferrable,
    this.maxDefer,
    required List<EventChoice> choices,
    required this.chronicleText,
    this.repeatable = false,
    this.specialRouteId,
    this.startsSpecialRoute = false,
    this.legacyEndingKey,
  }) : choices = List.unmodifiable(choices);

  factory EventDefinition.fromJson(Map<String, dynamic> json) {
    final rawChoices = json['choices'] as List<dynamic>? ?? const [];
    return EventDefinition(
      eventId: json['event_id'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      category: EventCategory.fromId(json['category'] as String),
      yearMin: json['year_min'] as int? ?? 15,
      yearMax: json['year_max'] as int? ?? 120,
      conditions: EventConditions.fromJson(
        json['conditions'] == null
            ? null
            : Map<String, dynamic>.from(json['conditions'] as Map),
      ),
      weight: (json['weight'] as num?)?.toInt() ?? 10,
      deferrable: json['deferrable'] as bool? ?? false,
      maxDefer: json['max_defer'] as int?,
      choices: rawChoices
          .map(
            (item) =>
                EventChoice.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList(),
      chronicleText: json['chronicle_text'] as String? ?? json['title'] as String,
      repeatable: json['repeatable'] as bool? ?? false,
      specialRouteId: json['special_route_id'] as String?,
      startsSpecialRoute: json['starts_special_route'] as bool? ?? false,
      legacyEndingKey: json['legacy_ending_key'] as String?,
    );
  }

  final String eventId;
  final String title;
  final String description;
  final EventCategory category;
  final int yearMin;
  final int yearMax;
  final EventConditions conditions;
  final int weight;
  final bool deferrable;
  final int? maxDefer;
  final List<EventChoice> choices;
  final String chronicleText;
  final bool repeatable;

  /// 장기 특수 스토리 루트 ID (진행 중 다른 시작 이벤트 차단).
  final String? specialRouteId;
  final bool startsSpecialRoute;

  /// 전생 엔딩 소문 이벤트일 때 `{legacy_name}` 치환에 사용할 엔딩 ID.
  final String? legacyEndingKey;
}

List<String> _stringList(Object? raw) {
  if (raw is! List) return const [];
  return raw.map((item) => item.toString()).toList();
}
