import '../config/game_config.dart';
import '../models/character.dart';
import '../models/chronicle_entry.dart';
import '../models/event_definition.dart';
import '../models/stats.dart';
import 'aging_service.dart';
import 'event_resolver.dart';
import 'event_scheduler.dart';

/// 다음 해 진행 결과.
class YearAdvanceResult {
  YearAdvanceResult({
    required this.character,
    required List<CharacterEventState> newEvents,
    required List<String> expiredEventIds,
    required this.graduatedThisYear,
    required this.ageBand,
    required Map<StatType, double> statDeltas,
    this.naturalDeathOccurred = false,
  }) : newEvents = List.unmodifiable(newEvents),
       expiredEventIds = List.unmodifiable(expiredEventIds),
       statDeltas = Map.unmodifiable(statDeltas);

  final Character character;
  final List<CharacterEventState> newEvents;
  final List<String> expiredEventIds;
  final bool graduatedThisYear;
  final AgeBand ageBand;
  final Map<StatType, double> statDeltas;
  final bool naturalDeathOccurred;
}

/// 아카데미 프롤로그 및 연간 진행 상태 머신 (구상안 5장, 6.1~6.3, 7장).
class YearlyProgressionService {
  YearlyProgressionService({
    EventScheduler? scheduler,
    AgingService? agingService,
  }) : _scheduler = scheduler ?? EventScheduler(),
       _agingService = agingService ?? AgingService();

  final EventScheduler _scheduler;
  final AgingService _agingService;

  /// 아카데미 프롤로그를 완료하거나 스킵하고 첫 해(15세) 이벤트를 배정한다.
  ///
  /// [entranceExamChoiceId]가 주어지면 입학 시험을 튜토리얼 단계에서 즉시 치른 것으로
  /// 처리(`completed`)하고 본편 1주차에는 보류 가능한(deferrable) 사건만 배치한다.
  /// [resolvedExamCodexUnlocks]는 외부에서 도감 보상을 저장할 때 사용한다.
  Character completeAcademyPrologue({
    required Character character,
    required List<EventDefinition> eventPool,
    required bool skipped,
    String? orientationChronicleText,
    String? bonusFlag,
    String? entranceExamChoiceId,
    List<CodexUnlockNotice>? outExamCodexUnlocks,
    Set<String> accountFlags = const {},
    int codexCount = 0,
    int totalRuns = 1,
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

    // 입학 첫 해(15세) 입학 시험 처리:
    // - 튜토리얼에서 선택지를 골랐다면 즉시 완료 처리(completed)
    // - 스킵 등 미선택 시에는 기존처럼 requiredPending으로 15세에 고정 배정
    final hasEntranceExam = updated.eventStates.any(
      (s) => s.eventId == 'EVT_ACADEMY_ENTRANCE_EXAM_059',
    );
    EventDefinition? examDef;
    for (final e in eventPool) {
      if (e.eventId == 'EVT_ACADEMY_ENTRANCE_EXAM_059') {
        examDef = e;
        break;
      }
    }

    final pinnedStates = <CharacterEventState>[];
    if (!hasEntranceExam && examDef != null) {
      if (entranceExamChoiceId != null) {
        final chosen = examDef.choices.firstWhere(
          (c) => c.choiceId == entranceExamChoiceId,
          orElse: () => examDef!.choices.first,
        );
        final examRes = EventResolver().resolveChoice(
          character: updated,
          event: examDef,
          choice: chosen,
          timestamp: now,
        );
        updated = examRes.character.copyWith(
          flags: {...examRes.character.flags, 'academy_exam_completed'},
        );
        outExamCodexUnlocks?.addAll(examRes.codexUnlocks);
      } else {
        pinnedStates.add(
          CharacterEventState(
            eventId: 'EVT_ACADEMY_ENTRANCE_EXAM_059',
            status: EventStatus.requiredPending,
            appearedAtAge: GameConfig.startingAge,
          ),
        );
      }
    }

    // 입학 첫 해(15세)의 추가 연간 이벤트가 아직 없으면 배정한다.
    // (입학 시험이 이미 같은 해 필수 슬롯을 차지하므로 필수 이벤트가 중복 배정되지 않는다.)
    final hasExtraFirstYearEvent = updated.eventStates.any(
      (s) =>
          s.appearedAtAge == updated.age &&
          s.eventId != 'EVT_ACADEMY_ENTRANCE_EXAM_059',
    );
    if (!hasExtraFirstYearEvent) {
      final schedule = _scheduler.selectEventsForYear(
        character: updated.copyWith(
          eventStates: [...updated.eventStates, ...pinnedStates],
        ),
        eventPool: eventPool,
        accountFlags: accountFlags,
        codexCount: codexCount,
        totalRuns: totalRuns,
        overrideCount: overrideFirstYearCount,
      );
      final newStates = _buildEventStates(
        age: updated.age,
        events: schedule.selectedEvents,
      );
      final remainingFollowUps = List<String>.from(updated.pendingFollowUpIds)
        ..removeWhere(schedule.consumedFollowUpIds.contains);
      updated = updated.copyWith(
        eventStates: [...updated.eventStates, ...pinnedStates, ...newStates],
        pendingFollowUpIds: remainingFollowUps,
      );
    } else if (pinnedStates.isNotEmpty) {
      updated = updated.copyWith(
        eventStates: [...updated.eventStates, ...pinnedStates],
      );
    }

    return updated;
  }

  /// 필수 이벤트 완료 여부를 확인한 뒤 다음 해로 진행한다.
  ///
  /// 1. 필수 미완료 이벤트가 남아 있으면 예외 발생
  /// 2. 나이 +1 및 아카데미 졸업 전환
  /// 3. 연령별 성장·노화 적용 (`double` 누적, 고령 자연사 판정)
  /// 4. 기한이 지난 보류 이벤트 만료 처리 및 연대기 기록
  /// 5. 올해의 신규 이벤트 1~3개 추첨 (이월 이벤트와 별도 유지)
  YearAdvanceResult advanceYear({
    required Character character,
    required List<EventDefinition> eventPool,
    Set<String> accountFlags = const {},
    int codexCount = 0,
    int totalRuns = 1,
    int? overrideEventCount,
    bool applyAging = true,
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

    // 1. 아카데미 졸업 전환 및 수석 졸업 판정 (재학 기간: startingAge ~ academyEndAge)
    var academyPhase = character.academyPhase;
    var graduatedThisYear = false;
    var isTopGraduate = character.isAcademyTopGraduate;
    if (academyPhase == AcademyPhase.enrolled &&
        newAge > GameConfig.academyEndAge) {
      academyPhase = AcademyPhase.graduated;
      graduatedThisYear = true;
      isTopGraduate =
          character.stats.total >= GameConfig.academyTopGraduateStatSumThreshold ||
          (character.flags.contains('academy_exam_completed') &&
              character.socialStatus >= GameConfig.academyTopGraduateMinStatus);
      chronicle.add(
        ChronicleEntry(
          age: newAge,
          eventId: isTopGraduate
              ? 'academy_top_graduation'
              : 'academy_graduation',
          narrativeText: isTopGraduate
              ? '${GameConfig.academyEndAge}세의 과정을 수석으로 마치고 왕립 아카데미를 졸업했다!'
              : '${GameConfig.academyEndAge}세의 과정을 마치고 왕립 아카데미를 졸업해 '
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
      isAcademyTopGraduate: isTopGraduate,
      eventStates: updatedStates,
      chronicle: chronicle,
    );

    // 3. 연령별 성장·노화 적용
    var ageBand = _agingService.getAgeBand(newAge);
    var statDeltas = <StatType, double>{};
    var naturalDeathOccurred = false;
    if (applyAging) {
      final aging = _agingService.applyAnnualAging(agedCharacter);
      agedCharacter = aging.character;
      ageBand = aging.ageBand;
      statDeltas = aging.deltas;
      naturalDeathOccurred = aging.naturalDeathOccurred;
    }

    if (naturalDeathOccurred) {
      return YearAdvanceResult(
        character: agedCharacter,
        newEvents: const [],
        expiredEventIds: expiredEventIds,
        graduatedThisYear: graduatedThisYear,
        ageBand: ageBand,
        statDeltas: statDeltas,
        naturalDeathOccurred: true,
      );
    }

    // 4. 신규 연간 이벤트 1~3개 추첨
    final schedule = _scheduler.selectEventsForYear(
      character: agedCharacter,
      eventPool: eventPool,
      accountFlags: accountFlags,
      codexCount: codexCount,
      totalRuns: totalRuns,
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
      ageBand: ageBand,
      statDeltas: statDeltas,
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
        deadline: event.deferrable && event.maxDefer != null
            ? age + event.maxDefer!
            : null,
      );
    }).toList();
  }
}
