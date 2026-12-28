import '../config/game_config.dart';
import '../models/character.dart';
import '../models/chronicle_entry.dart';
import '../models/event_definition.dart';
import 'event_scheduler.dart';

/// 다음 해 진행 결과.
class YearAdvanceResult {
  YearAdvanceResult({
    required this.character,
    required List<CharacterEventState> newEvents,
    required List<String> expiredEventIds,
    required this.graduatedThisYear,
  }) : newEvents = List.unmodifiable(newEvents),
       expiredEventIds = List.unmodifiable(expiredEventIds);

  final Character character;
  final List<CharacterEventState> newEvents;
  final List<String> expiredEventIds;
  final bool graduatedThisYear;
}

/// 아카데미 프롤로그 및 연간 진행 상태 머신 (구상안 5장, 6.1~6.3).
class YearlyProgressionService {
  YearlyProgressionService({EventScheduler? scheduler})
    : _scheduler = scheduler ?? EventScheduler();

  final EventScheduler _scheduler;

  /// 아카데미 프롤로그를 완료하거나 스킵하고 첫 해(15세) 이벤트를 배정한다.
  Character completeAcademyPrologue({
    required Character character,
    required List<EventDefinition> eventPool,
    required bool skipped,
    String? orientationChronicleText,
    String? bonusFlag,
    int? overrideFirstYearCount,
    DateTime? timestamp,
  }) {
    final now = timestamp ?? DateTime.now().toUtc();
    final flags = Set<String>.from(character.flags)
      ..add(
        skipped
            ? GameConfig.academyPrologueSkippedFlag
            : GameConfig.academyPrologueDoneFlag,
      );
    if (bonusFlag != null && bonusFlag.isNotEmpty) {
      flags.add(bonusFlag);
    }

    final chronicle = List<ChronicleEntry>.from(character.chronicle)
      ..add(
        ChronicleEntry(
          age: character.age,
          eventId: skipped ? 'academy_prologue_skip' : 'academy_prologue',
          narrativeText:
              orientationChronicleText ??
              (skipped
                  ? '아카데미 오리엔테이션을 마치고 곧바로 학업과 일상을 시작했다.'
                  : '왕립 아카데미의 교정을 둘러보며 새로운 출발을 다짐했다.'),
          timestamp: now,
        ),
      );

    var updated = character.copyWith(flags: flags, chronicle: chronicle);

    // 입학 첫 해(15세)의 연간 이벤트가 아직 없으면 즉시 배정한다.
    if (updated.currentYearEvents.isEmpty) {
      final schedule = _scheduler.selectEventsForYear(
        character: updated,
        eventPool: eventPool,
        overrideCount: overrideFirstYearCount,
      );
      final newStates = _buildEventStates(
        age: updated.age,
        events: schedule.selectedEvents,
      );
      final remainingFollowUps =
          List<String>.from(updated.pendingFollowUpIds)
            ..removeWhere(schedule.consumedFollowUpIds.contains);
      updated = updated.copyWith(
        eventStates: [...updated.eventStates, ...newStates],
        pendingFollowUpIds: remainingFollowUps,
      );
    }

    return updated;
  }

  /// 필수 이벤트 완료 여부를 확인한 뒤 다음 해로 진행한다.
  ///
  /// 1. 필수 미완료 이벤트가 남아 있으면 예외 발생
  /// 2. 나이 +1
  /// 3. 아카데미 졸업 나이 초과 시 졸업 상태 전환 및 연대기 기록
  /// 4. 기한이 지난 보류 이벤트 만료 처리 및 연대기 기록
  /// 5. 올해의 신규 이벤트 1~3개 추첨 (이월 이벤트와 별도 유지)
  YearAdvanceResult advanceYear({
    required Character character,
    required List<EventDefinition> eventPool,
    int? overrideEventCount,
    DateTime? timestamp,
  }) {
    if (character.hasUnresolvedRequiredEvents) {
      throw StateError(
        'Cannot advance year while required events remain unresolved.',
      );
    }

    final now = timestamp ?? DateTime.now().toUtc();
    final newAge = character.age + 1;
    final chronicle = List<ChronicleEntry>.from(character.chronicle);
    final updatedStates = List<CharacterEventState>.from(character.eventStates);
    final eventById = {for (final event in eventPool) event.eventId: event};

    // 1. 아카데미 졸업 전환 (재학 기간: startingAge ~ academyEndAge)
    var academyPhase = character.academyPhase;
    var graduatedThisYear = false;
    if (academyPhase == AcademyPhase.enrolled &&
        newAge > GameConfig.academyEndAge) {
      academyPhase = AcademyPhase.graduated;
      graduatedThisYear = true;
      chronicle.add(
        ChronicleEntry(
          age: newAge,
          eventId: 'academy_graduation',
          narrativeText:
              '${GameConfig.academyEndAge}세의 과정을 마치고 왕립 아카데미를 졸업해 '
              '넓은 세계로 발걸음을 내디뎠다.',
          timestamp: now,
        ),
      );
    }

    // 2. 기한 초과 보류 이벤트 만료 처리 및 이월 횟수 집계
    final expiredEventIds = <String>[];
    for (var i = 0; i < updatedStates.length; i++) {
      final state = updatedStates[i];
      if (state.status != EventStatus.deferrable) continue;
      if (state.deadline != null && newAge > state.deadline!) {
        updatedStates[i] = state.copyWith(status: EventStatus.expired);
        expiredEventIds.add(state.eventId);
        final title = eventById[state.eventId]?.title ?? state.eventId;
        chronicle.add(
          ChronicleEntry(
            age: newAge,
            eventId: state.eventId,
            outcomeId: 'expired',
            narrativeText: '미뤄 두었던 "$title"의 기한이 지나 기회가 사라졌다.',
            timestamp: now,
          ),
        );
      } else if (state.deferCount <= (character.age - state.appearedAtAge)) {
        updatedStates[i] = state.copyWith(deferCount: state.deferCount + 1);
      }
    }

    var agedCharacter = character.copyWith(
      age: newAge,
      academyPhase: academyPhase,
      eventStates: updatedStates,
      chronicle: chronicle,
    );

    // 3. 신규 연간 이벤트 1~3개 추첨
    final schedule = _scheduler.selectEventsForYear(
      character: agedCharacter,
      eventPool: eventPool,
      overrideCount: overrideEventCount,
    );
    final newEventStates = _buildEventStates(
      age: newAge,
      events: schedule.selectedEvents,
    );
    final remainingFollowUps = List<String>.from(
      agedCharacter.pendingFollowUpIds,
    )..removeWhere(schedule.consumedFollowUpIds.contains);

    agedCharacter = agedCharacter.copyWith(
      eventStates: [...agedCharacter.eventStates, ...newEventStates],
      pendingFollowUpIds: remainingFollowUps,
    );

    return YearAdvanceResult(
      character: agedCharacter,
      newEvents: newEventStates,
      expiredEventIds: expiredEventIds,
      graduatedThisYear: graduatedThisYear,
    );
  }

  List<CharacterEventState> _buildEventStates({
    required int age,
    required List<EventDefinition> events,
  }) {
    return events.map((event) {
      return CharacterEventState(
        eventId: event.eventId,
        status: event.deferrable
            ? EventStatus.deferrable
            : EventStatus.requiredPending,
        appearedAtAge: age,
        deadline:
            event.deferrable && event.maxDefer != null
                ? age + event.maxDefer!
                : null,
      );
    }).toList();
  }
}
