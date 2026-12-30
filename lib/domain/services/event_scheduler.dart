import '../config/game_config.dart';
import '../models/character.dart';
import '../models/event_definition.dart';
import 'random_provider.dart';

/// 이벤트 스케줄링 결과.
class EventScheduleResult {
  EventScheduleResult({
    required List<EventDefinition> selectedEvents,
    required List<String> consumedFollowUpIds,
  }) : selectedEvents = List.unmodifiable(selectedEvents),
       consumedFollowUpIds = List.unmodifiable(consumedFollowUpIds);

  final List<EventDefinition> selectedEvents;
  final List<String> consumedFollowUpIds;
}

/// 조건·가중치 기반으로 연간 이벤트를 추첨하는 스케줄러 (구상안 6.2, 6.5).
class EventScheduler {
  EventScheduler({RandomProvider? randomProvider})
    : _random = randomProvider ?? RandomProvider();

  final RandomProvider _random;

  /// 구상안 6.2 제안 확률(1개 65% / 2개 25% / 3개 10%)에 따라 올해 이벤트 개수를 결정한다.
  int rollAnnualEventCount() {
    final totalWeight =
        GameConfig.eventCountOneWeight +
        GameConfig.eventCountTwoWeight +
        GameConfig.eventCountThreeWeight;
    final roll = _random.nextInt(totalWeight);
    if (roll < GameConfig.eventCountOneWeight) {
      return 1;
    }
    if (roll <
        GameConfig.eventCountOneWeight + GameConfig.eventCountTwoWeight) {
      return 2;
    }
    return 3;
  }

  /// 캐릭터의 현재 상태(및 계정 메타 플래그/도감 수)가 [event]의 발생 조건을 만족하는지 검사한다.
  bool isEligible(
    Character character,
    EventDefinition event, {
    Set<String> accountFlags = const {},
    int codexCount = 0,
    int totalRuns = 1,
  }) {
    if (character.age < event.yearMin || character.age > event.yearMax) {
      return false;
    }

    // 특수 루트 제어: 실패·포기한 루트는 이번 생 재등장 금지,
    // 진행 중인 다른 특수 루트가 있을 때 새 특수 루트 시작 이벤트 차단.
    final routeId = event.specialRouteId;
    if (routeId != null && character.failedSpecialRoutes.contains(routeId)) {
      return false;
    }
    if (event.startsSpecialRoute &&
        character.activeSpecialRouteId != null &&
        character.activeSpecialRouteId != routeId) {
      return false;
    }

    final statesForEvent = character.eventStates
        .where((state) => state.eventId == event.eventId)
        .toList();
    if (statesForEvent.any((state) => state.isPending)) {
      return false;
    }
    if (!event.repeatable && statesForEvent.isNotEmpty) {
      return false;
    }

    final conditions = event.conditions;
    if (conditions.academyPhase != null &&
        character.academyPhase != conditions.academyPhase) {
      return false;
    }
    if (conditions.races.isNotEmpty &&
        !conditions.races.contains(character.raceId)) {
      return false;
    }
    if (conditions.classes.isNotEmpty &&
        !conditions.classes.contains(character.classId)) {
      return false;
    }
    if (conditions.traits.isNotEmpty &&
        !conditions.traits.any(character.traitIds.contains)) {
      return false;
    }
    for (final entry in conditions.minStats.entries) {
      if (character.stats.getValue(entry.key) < entry.value) {
        return false;
      }
    }
    final combinedFlags = accountFlags.isEmpty
        ? character.flags
        : {...character.flags, ...accountFlags};
    if (!conditions.requiredFlags.every(combinedFlags.contains)) {
      return false;
    }
    if (conditions.excludedFlags.any(combinedFlags.contains)) {
      return false;
    }
    if (conditions.minGold != null && character.gold < conditions.minGold!) {
      return false;
    }
    if (conditions.minSocialStatus != null &&
        character.socialStatus < conditions.minSocialStatus!) {
      return false;
    }
    if (conditions.minCodexCount != null &&
        codexCount < conditions.minCodexCount!) {
      return false;
    }
    if (conditions.minStatSum != null &&
        character.stats.total < conditions.minStatSum!) {
      return false;
    }
    if (conditions.minRuns != null && totalRuns < conditions.minRuns!) {
      return false;
    }
    if (conditions.requiredItems.isNotEmpty &&
        !conditions.requiredItems.every(character.inventory.contains)) {
      return false;
    }
    for (final entry in conditions.minRelationships.entries) {
      if ((character.relationships[entry.key] ?? 0) < entry.value) {
        return false;
      }
    }
    if (conditions.minYearsSinceLastStep != null && routeId != null) {
      final lastAge = character.routeLastStepAge[routeId];
      if (lastAge != null &&
          (character.age - lastAge) < conditions.minYearsSinceLastStep!) {
        return false;
      }
    }
    if (conditions.minRouteStatGains.isNotEmpty && routeId != null) {
      final baseline = character.routeBaselineStats[routeId];
      if (baseline != null) {
        for (final entry in conditions.minRouteStatGains.entries) {
          final gained =
              character.stats.getValue(entry.key) -
              baseline.getValue(entry.key);
          if (gained + 1e-9 < entry.value) {
            return false;
          }
        }
      }
    }

    return true;
  }

  /// 후속 이벤트를 우선 확인한 뒤, 조건을 만족하는 후보군에서 가중치 기반으로 중복 없이 추첨한다.
  EventScheduleResult selectEventsForYear({
    required Character character,
    required List<EventDefinition> eventPool,
    Set<String> accountFlags = const {},
    int codexCount = 0,
    int totalRuns = 1,
    int? overrideCount,
  }) {
    final targetCount = (overrideCount ??
            (character.academyPhase == AcademyPhase.enrolled
                ? (rollAnnualEventCount() < 2 ? 2 : 3)
                : rollAnnualEventCount()))
        .clamp(1, 3);
    final selected = <EventDefinition>[];
    final consumedFollowUps = <String>[];

    final eventById = {for (final event in eventPool) event.eventId: event};

    // 1. 대기 중인 후속 이벤트 중 조건이 맞는 항목 우선 배정
    for (final followUpId in character.pendingFollowUpIds) {
      if (selected.length >= targetCount) break;
      final candidate = eventById[followUpId];
      if (candidate == null) continue;
      if (selected.any((e) => e.eventId == candidate.eventId)) continue;
      if (isEligible(
        character,
        candidate,
        accountFlags: accountFlags,
        codexCount: codexCount,
        totalRuns: totalRuns,
      )) {
        selected.add(candidate);
        consumedFollowUps.add(followUpId);
      }
    }

    // 2. 남은 슬롯을 가중치 기반 무작위 추첨으로 채움
    // 같은 해에 필수 이벤트(deferrable == false)가 2개 이상 동시에 뜨지 않도록 제한한다.
    // (입학 첫 해 15세에는 입학 시험이 이미 그 해 필수 자리를 차지한 것으로 간주)
    final hasRequiredThisYear =
        character.eventStates.any(
          (state) =>
              state.appearedAtAge == character.age &&
              (state.status == EventStatus.requiredPending ||
                  state.eventId == 'EVT_ACADEMY_ENTRANCE_EXAM_059'),
        ) ||
        selected.any((e) => !e.deferrable);

    var requiredPicked = hasRequiredThisYear;
    final remainingPool = eventPool
        .where(
          (event) =>
              event.weight > 0 &&
              (!requiredPicked || event.deferrable) &&
              isEligible(
                character,
                event,
                accountFlags: accountFlags,
                codexCount: codexCount,
                totalRuns: totalRuns,
              ) &&
              !selected.any((chosen) => chosen.eventId == event.eventId),
        )
        .toList();

    while (selected.length < targetCount && remainingPool.isNotEmpty) {
      final picked = _pickWeighted(remainingPool);
      selected.add(picked);
      remainingPool.remove(picked);
      if (!picked.deferrable && !requiredPicked) {
        requiredPicked = true;
        remainingPool.removeWhere((e) => !e.deferrable);
      }
    }

    return EventScheduleResult(
      selectedEvents: selected,
      consumedFollowUpIds: consumedFollowUps,
    );
  }

  EventDefinition _pickWeighted(List<EventDefinition> candidates) {
    final totalWeight = candidates.fold<int>(
      0,
      (sum, event) => sum + event.weight,
    );
    var roll = _random.nextInt(totalWeight);
    for (final event in candidates) {
      roll -= event.weight;
      if (roll < 0) {
        return event;
      }
    }
    return candidates.last;
  }
}
