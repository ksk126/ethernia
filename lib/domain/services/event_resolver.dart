import '../config/game_config.dart';
import '../models/character.dart';
import '../models/chronicle_entry.dart';
import '../models/event_definition.dart';
import '../models/stats.dart';
import 'random_provider.dart';

/// 도감 해금 요청 정보 (3주차 도감 UI와 연동).
class CodexUnlockNotice {
  const CodexUnlockNotice({
    required this.entryId,
    required this.categoryId,
  });

  final String entryId;
  final String categoryId;
}

/// 선택지 실행 결과 요약.
class EventResolutionResult {
  EventResolutionResult({
    required this.character,
    required this.outcome,
    required this.appliedEffectLabels,
    required this.codexUnlocks,
    this.checkPassed,
    this.successChance,
    this.triggeredEndingId,
    this.triggeredRetire = false,
    this.triggeredDeath = false,
  });

  final Character character;
  final EventOutcome outcome;
  final bool? checkPassed;
  final double? successChance;
  final List<String> appliedEffectLabels;
  final List<CodexUnlockNotice> codexUnlocks;
  final String? triggeredEndingId;
  final bool triggeredRetire;
  final bool triggeredDeath;

  bool get terminatesRun =>
      triggeredEndingId != null || triggeredRetire || triggeredDeath;
}

/// 이벤트 선택지 판정·효과 적용·보류 처리를 담당하는 서비스 (구상안 6.3, 15.5).
class EventResolver {
  EventResolver({RandomProvider? randomProvider})
    : _random = randomProvider ?? RandomProvider();

  final RandomProvider _random;

  /// 선택지 판정 성공 확률을 계산한다. (화면 힌트 표시에도 동일 식을 재사용)
  double calculateSuccessChance(Character character, EventCheck check) {
    final statValue = character.stats.getValue(check.stat);
    var chance = check.baseSuccessChance + (statValue - check.threshold) * 0.08;

    for (final entry in check.traitBonuses.entries) {
      if (character.traitIds.contains(entry.key)) {
        chance += entry.value;
      }
    }

    return chance.clamp(0.05, 0.95);
  }

  /// 선택지를 확정해 능력치·자원·관계·플래그·연대기·후속 이벤트를 갱신한다.
  EventResolutionResult resolveChoice({
    required Character character,
    required EventDefinition event,
    required EventChoice choice,
    bool? battleWonOverride,
    String? legacyName,
    DateTime? timestamp,
  }) {
    final now = timestamp ?? DateTime.now().toUtc();

    bool? checkPassed;
    double? successChance;
    final EventOutcome outcome;

    if (battleWonOverride != null && choice.failureOutcome != null) {
      checkPassed = battleWonOverride;
      outcome = battleWonOverride
          ? choice.successOutcome
          : choice.failureOutcome!;
    } else if (choice.outcomeVariants.isNotEmpty) {
      final matching = choice.outcomeVariants
          .where((v) => v.weight > 0 && v.matches(character))
          .toList();
      if (matching.isNotEmpty) {
        final totalWeight = matching.fold<int>(0, (sum, v) => sum + v.weight);
        var roll = _random.nextInt(totalWeight);
        ConditionalOutcome picked = matching.last;
        for (final variant in matching) {
          roll -= variant.weight;
          if (roll < 0) {
            picked = variant;
            break;
          }
        }
        outcome = picked.outcome;
      } else {
        outcome = choice.successOutcome;
      }
    } else if (choice.check != null && choice.failureOutcome != null) {
      successChance = calculateSuccessChance(character, choice.check!);
      checkPassed = _random.nextDouble() < successChance;
      outcome = checkPassed ? choice.successOutcome : choice.failureOutcome!;
    } else {
      outcome = choice.successOutcome;
    }

    var stats = character.stats;
    var gold = character.gold;
    var socialStatus = character.socialStatus;
    final inventory = List<String>.from(character.inventory);
    final relationships = Map<String, int>.from(character.relationships);
    final flags = Set<String>.from(character.flags);
    final failedRoutes = Set<String>.from(character.failedSpecialRoutes);
    final routeLastStepAge = Map<String, int>.from(character.routeLastStepAge);
    final routeBaselineStats =
        Map<String, Stats>.from(character.routeBaselineStats);
    var activeRouteId = character.activeSpecialRouteId;
    var clearActiveRoute = false;
    final effectLabels = <String>[];
    final codexUnlocks = <CodexUnlockNotice>[];
    String? triggeredEndingId;
    var triggeredRetire = false;
    var triggeredDeath = false;

    for (final effect in outcome.effects) {
      switch (effect.type) {
        case EventEffectType.statDelta:
          final statType = StatType.fromId(effect.target);
          stats = stats.addDelta(statType, effect.value);
          final sign = effect.value >= 0 ? '+' : '';
          effectLabels.add(
            '${statType.label} $sign${effect.value.toStringAsFixed(1)}',
          );
        case EventEffectType.goldDelta:
          final delta = effect.value.round();
          gold = (gold + delta).clamp(0, 9999999);
          final sign = delta >= 0 ? '+' : '';
          effectLabels.add('골드 $sign$delta');
        case EventEffectType.socialStatusDelta:
          final delta = effect.value.round();
          socialStatus += delta;
          final sign = delta >= 0 ? '+' : '';
          effectLabels.add('사회적 지위 $sign$delta');
        case EventEffectType.itemAdd:
          inventory.add(effect.target);
          effectLabels.add('아이템 획득: ${effect.target}');
        case EventEffectType.relationshipChange:
          final delta = effect.value.round();
          relationships[effect.target] =
              (relationships[effect.target] ?? 0) + delta;
          final sign = delta >= 0 ? '+' : '';
          effectLabels.add('관계 변화 (${effect.target}) $sign$delta');
        case EventEffectType.flagSet:
          flags.add(effect.target);
        case EventEffectType.codexUnlock:
          codexUnlocks.add(
            CodexUnlockNotice(
              entryId: effect.target,
              categoryId: effect.meta ?? 'secret',
            ),
          );
          effectLabels.add('도감 단서 발견');
        case EventEffectType.endingTrigger:
          triggeredEndingId = effect.target;
          effectLabels.add('엔딩 도달');
        case EventEffectType.retireTrigger:
          triggeredRetire = true;
          effectLabels.add('은퇴');
        case EventEffectType.deathTrigger:
          triggeredDeath = true;
          effectLabels.add('사망');
        case EventEffectType.routeStart:
          activeRouteId = effect.target;
          clearActiveRoute = false;
          routeLastStepAge[effect.target] = character.age;
          routeBaselineStats[effect.target] = stats;
          effectLabels.add('특수 루트 시작');
        case EventEffectType.routeComplete:
          if (activeRouteId == effect.target) {
            clearActiveRoute = true;
            activeRouteId = null;
          }
          effectLabels.add('특수 루트 완수');
        case EventEffectType.routeFail:
          if (activeRouteId == effect.target) {
            clearActiveRoute = true;
            activeRouteId = null;
          }
          failedRoutes.add(effect.target);
          effectLabels.add('루트 종료 (다른 길 가능)');
      }
    }

    final updatedStates = List<CharacterEventState>.from(character.eventStates);
    final pendingIndex = updatedStates.indexWhere(
      (state) => state.eventId == event.eventId && state.isPending,
    );
    if (pendingIndex >= 0) {
      updatedStates[pendingIndex] = updatedStates[pendingIndex].copyWith(
        status: EventStatus.completed,
        result: outcome.outcomeId,
      );
    } else {
      updatedStates.add(
        CharacterEventState(
          eventId: event.eventId,
          status: EventStatus.completed,
          appearedAtAge: character.age,
          result: outcome.outcomeId,
        ),
      );
    }

    final updatedFollowUps = List<String>.from(character.pendingFollowUpIds)
      ..removeWhere((id) => id == event.eventId);
    for (final followUpId in outcome.followUpEventIds) {
      if (!updatedFollowUps.contains(followUpId)) {
        updatedFollowUps.add(followUpId);
      }
    }

    final rawChronicleText = outcome.chronicleText ?? event.chronicleText;
    final chronicleText = legacyName == null
        ? rawChronicleText
        : rawChronicleText.replaceAll('{legacy_name}', legacyName);
    final resolvedResultText = legacyName == null
        ? outcome.resultText
        : outcome.resultText.replaceAll('{legacy_name}', legacyName);
    final resolvedOutcome = legacyName == null
        ? outcome
        : EventOutcome(
            outcomeId: outcome.outcomeId,
            resultText: resolvedResultText,
            chronicleText: chronicleText,
            effects: outcome.effects,
            followUpEventIds: outcome.followUpEventIds,
          );
    final updatedChronicle = List<ChronicleEntry>.from(character.chronicle)
      ..add(
        ChronicleEntry(
          age: character.age,
          eventId: event.eventId,
          choiceId: choice.choiceId,
          outcomeId: outcome.outcomeId,
          narrativeText: chronicleText,
          timestamp: now,
        ),
      );

    // 루트 소속 소챕터를 진행하면 직전 진행 나이와 능력치 스냅샷을 갱신한다.
    // (다음 소챕터의 쿨다운 및 상대 +N 성장 조건 판정에 사용)
    if (event.specialRouteId != null &&
        !failedRoutes.contains(event.specialRouteId)) {
      routeLastStepAge[event.specialRouteId!] = character.age;
      routeBaselineStats[event.specialRouteId!] = stats;
    }

    final updatedCharacter = character.copyWith(
      stats: stats,
      gold: gold,
      socialStatus: socialStatus,
      inventory: inventory,
      relationships: relationships,
      flags: flags,
      eventStates: updatedStates,
      chronicle: updatedChronicle,
      pendingFollowUpIds: updatedFollowUps,
      activeSpecialRouteId: activeRouteId,
      clearActiveSpecialRoute: clearActiveRoute,
      failedSpecialRoutes: failedRoutes,
      routeLastStepAge: routeLastStepAge,
      routeBaselineStats: routeBaselineStats,
    );

    return EventResolutionResult(
      character: updatedCharacter,
      outcome: resolvedOutcome,
      checkPassed: checkPassed,
      successChance: successChance,
      appliedEffectLabels: effectLabels,
      codexUnlocks: codexUnlocks,
      triggeredEndingId: triggeredEndingId,
      triggeredRetire: triggeredRetire,
      triggeredDeath: triggeredDeath,
    );
  }

  /// 보류 가능한 이벤트를 다음 해로 미룰 수 있는지 검사한다.
  bool canDefer(Character character, EventDefinition event) {
    if (!event.deferrable) return false;
    final pendingState = _findPendingState(character, event.eventId);
    if (pendingState == null || pendingState.status != EventStatus.deferrable) {
      return false;
    }
    if (event.maxDefer != null && pendingState.deferCount >= event.maxDefer!) {
      return false;
    }
    final yearsElapsed = character.age - pendingState.appearedAtAge;
    if (pendingState.deferCount > yearsElapsed) {
      return false;
    }
    final alreadyDeferred = pendingState.appearedAtAge < character.age;
    if (!alreadyDeferred &&
        character.deferredEvents.length >= GameConfig.maxActiveDeferredEvents) {
      return false;
    }
    return true;
  }

  /// 보류 횟수와 마감 나이를 갱신한다. 실제 이월과 만료는 연도 진행 시 처리된다.
  Character deferEvent({
    required Character character,
    required EventDefinition event,
  }) {
    if (!canDefer(character, event)) {
      throw StateError('Event "${event.eventId}" cannot be deferred.');
    }

    final updatedStates = List<CharacterEventState>.from(character.eventStates);
    final index = updatedStates.indexWhere(
      (state) => state.eventId == event.eventId && state.isPending,
    );
    final current = updatedStates[index];
    final computedDeadline =
        current.deadline ??
        (event.maxDefer == null
            ? null
            : current.appearedAtAge + event.maxDefer!);

    updatedStates[index] = current.copyWith(
      deferCount: current.deferCount + 1,
      deadline: computedDeadline,
    );

    return character.copyWith(eventStates: updatedStates);
  }

  CharacterEventState? _findPendingState(Character character, String eventId) {
    for (final state in character.eventStates) {
      if (state.eventId == eventId && state.isPending) {
        return state;
      }
    }
    return null;
  }
}
