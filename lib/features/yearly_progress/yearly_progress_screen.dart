import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../data/repositories/local/content_repository.dart';
import '../../data/repositories/local/local_save_repository.dart';
import '../../domain/config/game_config.dart';
import '../../domain/models/account_progress.dart';
import '../../domain/models/character.dart';
import '../../domain/models/event_definition.dart';
import '../../domain/models/monster.dart';
import '../../domain/models/stats.dart';
import '../../domain/services/academy_service.dart';
import '../../domain/services/academy_story_service.dart';
import '../../domain/services/aging_service.dart';
import '../../domain/services/battle_resolver.dart';
import '../../domain/services/codex_service.dart';
import '../../domain/services/event_resolver.dart';
import '../../domain/services/event_scheduler.dart';
import '../../domain/services/job_advancement_service.dart';
import '../../domain/services/reincarnation_service.dart';
import '../../domain/services/reincarnation_shop_service.dart';
import '../../domain/services/reincarnation_tips.dart';
import '../../domain/services/run_ending_service.dart';
import '../../domain/services/weekly_simulation_service.dart';
import '../../domain/services/yearly_progression_service.dart';
import '../battle/battle_stage_view.dart';
import 'weekly_timeline_view.dart';

/// 연간 진행 및 이벤트 처리 화면 (구상안 6장, 7장, 9장, 11장, 14.2).
class YearlyProgressScreen extends StatefulWidget {
  const YearlyProgressScreen({
    super.key,
    this.saveRepository,
    this.contentRepository,
    this.eventResolver,
    this.battleResolver,
    this.progressionService,
  });

  final SaveRepository? saveRepository;
  final ContentRepository? contentRepository;
  final EventResolver? eventResolver;
  final BattleResolver? battleResolver;
  final YearlyProgressionService? progressionService;

  @override
  State<YearlyProgressScreen> createState() => _YearlyProgressScreenState();
}

class _YearlyProgressScreenState extends State<YearlyProgressScreen> {
  static const CodexService _codexService = CodexService();
  static const RunEndingService _runEndingService = RunEndingService();
  static const ReincarnationService _reincarnationService =
      ReincarnationService();
  static const ReincarnationShopService _shopService =
      ReincarnationShopService();
  static const AcademyService _academyService = AcademyService();
  static const AcademyStoryService _academyStoryService = AcademyStoryService();
  static const JobAdvancementService _promotionService =
      JobAdvancementService();

  late final SaveRepository _saveRepository;
  late final ContentRepository _contentRepository;
  late final EventResolver _eventResolver;
  late final BattleResolver _battleResolver;
  late final YearlyProgressionService _progressionService;
  final WeeklySimulationService _weeklyService = WeeklySimulationService();
  final AgingService _agingService = AgingService();
  final EventScheduler _eventScheduler = EventScheduler();

  Character? _character;
  AccountProgress? _account;
  GameContentBundle? _content;
  String? _error;
  bool _isBusy = false;
  String? _lastAgingSummary;

  // 주간 일정 · 아카데미 시간표 · 방학 상태
  final List<WeeklyActivityOption> _selectedActivities = [];
  final List<String> _draftTimetableIds = [];
  String? _draftBreakActivityId;
  WeeklySimulationPlan? _activeWeekPlan;

  @override
  void initState() {
    super.initState();
    _saveRepository = widget.saveRepository ?? LocalSaveRepository();
    _contentRepository = widget.contentRepository ?? ContentRepository();
    _eventResolver = widget.eventResolver ?? EventResolver();
    _battleResolver = widget.battleResolver ?? BattleResolver();
    _progressionService =
        widget.progressionService ?? YearlyProgressionService();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        _saveRepository.loadCurrentCharacter(),
        _contentRepository.loadInitialContent(),
        _saveRepository.loadAccountProgress(),
      ]);
      final character = results[0] as Character?;
      final content = results[1] as GameContentBundle;
      final account = results[2] as AccountProgress;

      if (!mounted) return;
      if (character == null) {
        context.go(AppRouter.titlePath);
        return;
      }
      if (!character.isAcademyPrologueFinished) {
        context.go(AppRouter.academyPath);
        return;
      }

      setState(() {
        _character = character;
        _content = content;
        _account = account;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '진행 데이터를 불러오지 못했습니다: $error';
      });
    }
  }

  Future<void> _openEvent(
    CharacterEventState state,
    EventDefinition definition,
  ) async {
    final character = _character;
    final content = _content;
    if (character == null || content == null || _isBusy) return;

    RunEndingResult? pendingEnding;
    final legacyName =
        (definition.legacyEndingKey != null && _account != null)
        ? ReincarnationTips.findLegacyCharacterName(
            _account!,
            definition.legacyEndingKey!,
          )
        : null;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF171A27),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => _EventDetailSheet(
        character: character,
        eventState: state,
        event: definition,
        content: content,
        resolver: _eventResolver,
        battleResolver: _battleResolver,
        bonusMaxHp: _account == null
            ? 0
            : _reincarnationService.permanentHpBonusFor(_account!),
        combatModifiers: _account == null
            ? const ShopCombatModifiers()
            : _shopService.combatModifiersFor(_account!),
        legacyName: legacyName,
        onResolveChoice: (choice, {battleResult}) async {
          final isEscaped =
              battleResult != null &&
              battleResult.outcome == BattleOutcomeType.escaped;

          Character workingCharacter = character;
          if (battleResult != null) {
            var updatedInventory = workingCharacter.inventory;
            if (battleResult.consumedReviveItems.isNotEmpty) {
              updatedInventory = List<String>.from(updatedInventory);
              for (final consumedId in battleResult.consumedReviveItems) {
                final removeIdx = updatedInventory.indexOf(consumedId);
                if (removeIdx >= 0) {
                  updatedInventory.removeAt(removeIdx);
                }
              }
            }
            workingCharacter = workingCharacter.copyWith(
              gold: workingCharacter.gold + battleResult.goldReward,
              inventory: updatedInventory,
            );
          }

          final result = isEscaped
              ? _resolveEscapedBattle(workingCharacter, definition, choice)
              : _eventResolver.resolveChoice(
                  character: workingCharacter,
                  event: definition,
                  choice: choice,
                  battleWonOverride: battleResult?.isVictory,
                  legacyName: legacyName,
                );

          final persisted = await _persistAfterEvent(
            result: result,
            battleResult: battleResult,
            content: content,
          );
          if (persisted.ending != null) {
            pendingEnding = persisted.ending;
          } else if (mounted) {
            setState(() {
              _character = persisted.character;
            });
            if (persisted.codexRewardNotes.isNotEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(persisted.codexRewardNotes.join(' · ')),
                ),
              );
            }
          }
          return result;
        },
        onDefer: () async {
          final deferred = _eventResolver.deferEvent(
            character: character,
            event: definition,
          );
          await _saveRepository.saveCurrentCharacter(deferred);
          if (mounted) {
            setState(() {
              _character = deferred;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '"${definition.title}" 사건을 다음 해로 보류했습니다.',
                ),
              ),
            );
          }
        },
      ),
    );

    if (pendingEnding != null && mounted) {
      context.go(AppRouter.runSummaryPath, extra: pendingEnding);
    }
  }

  EventResolutionResult _resolveEscapedBattle(
    Character character,
    EventDefinition event,
    EventChoice choice,
  ) {
    final updatedStates = List<CharacterEventState>.from(character.eventStates);
    final idx = updatedStates.indexWhere(
      (s) => s.eventId == event.eventId && s.isPending,
    );
    if (idx >= 0) {
      updatedStates[idx] = updatedStates[idx].copyWith(
        status: EventStatus.completed,
        result: 'escaped',
      );
    }
    return EventResolutionResult(
      character: character.copyWith(eventStates: updatedStates),
      outcome: EventOutcome(
        outcomeId: 'escaped',
        resultText: '위험을 피하고 무사히 후퇴했습니다.',
      ),
      appliedEffectLabels: const ['전투 후퇴'],
      codexUnlocks: const [],
    );
  }

  Future<({
    RunEndingResult? ending,
    Character character,
    List<String> codexRewardNotes,
  })> _persistAfterEvent({
    required EventResolutionResult result,
    required GameContentBundle content,
    BattleResult? battleResult,
  }) async {
    var account = await _saveRepository.loadAccountProgress();
    var earnedCodexCurrency = 0;
    final rewardNotes = <String>[];

    // 전투 조우/승리 몬스터 도감 기록 및 완성 시 1회 보상 지급
    if (battleResult != null) {
      final entryId = battleResult.monster.codexEntryId;
      final def = content.findCodexDefinition(entryId);
      final outcome = _codexService.unlockOrAdvanceWithReward(
        account: account,
        entryId: entryId,
        category: CodexCategory.monster,
        discoverer: result.character,
        historyNote: '${result.character.age}세 전투 조우 (${battleResult.outcome.label})',
        advanceIfUnlocked: battleResult.isVictory,
        definition: def,
      );
      account = outcome.account;
      if (outcome.currencyEarned > 0) {
        earnedCodexCurrency += outcome.currencyEarned;
        rewardNotes.add(
          '도감 완성 [${def?.title ?? entryId}] 환생 재화 +${outcome.currencyEarned}',
        );
      }
    }

    // 이벤트 도감 해금 처리 및 완성 시 1회 보상 지급
    for (final notice in result.codexUnlocks) {
      final def = content.findCodexDefinition(notice.entryId);
      final outcome = _codexService.unlockOrAdvanceWithReward(
        account: account,
        entryId: notice.entryId,
        category: CodexCategory.fromId(notice.categoryId),
        discoverer: result.character,
        historyNote: '${result.character.age}세 사건 중 발견',
        advanceIfUnlocked: true,
        definition: def,
      );
      account = outcome.account;
      if (outcome.currencyEarned > 0) {
        earnedCodexCurrency += outcome.currencyEarned;
        rewardNotes.add(
          '도감 완성 [${def?.title ?? notice.entryId}] 환생 재화 +${outcome.currencyEarned}',
        );
      }
    }

    final updatedFlags = Set<String>.from(result.character.flags);
    if (result.character.academyPhase == AcademyPhase.enrolled) {
      final lastEventId = result.character.chronicle.isNotEmpty
          ? result.character.chronicle.last.eventId
          : '';
      if (lastEventId != 'EVT_ACADEMY_ENTRANCE_EXAM_059' &&
          result.checkPassed != false) {
        if (lastEventId == 'EVT_ACADEMY_LOST_FAMILIAR_089' ||
            lastEventId == 'EVT_ACADEMY_PROF_DWORNELL_053' ||
            lastEventId == 'EVT_FOREST_SLIME_013' ||
            lastEventId == 'EVT_ACADEMY_ENGINEER_004' ||
            lastEventId == 'EVT_ACADEMY_CHAPEL_005' ||
            (battleResult != null && battleResult.isVictory)) {
          updatedFlags.add('academy_problem_solved');
        }
      }
      if (result.checkPassed == false) {
        updatedFlags.add('academy_experienced_failure');
      }
    }

    final updatedCharacter = result.character.copyWith(
      flags: updatedFlags,
      codexCurrencyEarned:
          result.character.codexCurrencyEarned + earnedCodexCurrency,
    );

    if (result.terminatesRun) {
      final finalStatus = result.triggeredEndingId != null
          ? RunStatus.ended
          : (result.triggeredDeath ? RunStatus.died : RunStatus.retired);
      final endingDef = result.triggeredEndingId == null
          ? null
          : content.findEnding(result.triggeredEndingId!);
      final endingResult = _runEndingService.finalizeRun(
        character: updatedCharacter,
        account: account,
        finalStatus: finalStatus,
        ending: endingDef,
        race: content.findRace(updatedCharacter.raceId),
        characterClass: content.findClass(updatedCharacter.classId),
        relationshipNameMap: _buildRelationshipNames(content),
      );
      await _saveRepository.saveAccountProgress(endingResult.account);
      await _saveRepository.clearCurrentCharacter();
      return (
        ending: endingResult,
        character: updatedCharacter,
        codexRewardNotes: rewardNotes,
      );
    }

    await _saveRepository.saveCurrentCharacter(updatedCharacter);
    await _saveRepository.saveAccountProgress(account);
    if (mounted) {
      _account = account;
    }
    return (
      ending: null,
      character: updatedCharacter,
      codexRewardNotes: rewardNotes,
    );
  }

  Future<void> _handleNextYear() async {
    final character = _character;
    final content = _content;
    if (character == null || content == null || _isBusy) return;
    if (character.hasUnresolvedRequiredEvents) return;

    setState(() {
      _isBusy = true;
    });

    try {
      final account = await _saveRepository.loadAccountProgress();
      final result = _progressionService.advanceYear(
        character: character,
        eventPool: content.events,
        accountFlags: account.unlockedStoryFlags,
        codexCount: account.codex.length,
        totalRuns: account.totalRuns,
      );

      if (result.naturalDeathOccurred) {
        final endingResult = _runEndingService.finalizeRun(
          character: result.character,
          account: account,
          finalStatus: RunStatus.died,
          race: content.findRace(result.character.raceId),
          characterClass: content.findClass(result.character.classId),
          relationshipNameMap: _buildRelationshipNames(content),
          customChronicleLine:
              '${result.character.age}세에 오랜 세월을 뒤로하고 평온히 눈을 감았다.',
        );
        await _saveRepository.saveAccountProgress(endingResult.account);
        await _saveRepository.clearCurrentCharacter();
        if (!mounted) return;
        context.go(AppRouter.runSummaryPath, extra: endingResult);
        return;
      }

      await _saveRepository.saveCurrentCharacter(result.character);

      final deltaSummary = _formatAgingSummary(result);

      if (!mounted) return;
      setState(() {
        _character = result.character;
        _account = account;
        _lastAgingSummary = deltaSummary;
        _isBusy = false;
      });

      final messages = <String>[];
      if (result.graduatedThisYear) {
        messages.add(
          result.character.isAcademyTopGraduate
              ? '왕립 아카데미를 수석으로 졸업했습니다!'
              : '왕립 아카데미를 졸업했습니다!',
        );
      }
      if (result.expiredEventIds.isNotEmpty) {
        messages.add('기한 만료된 사건 ${result.expiredEventIds.length}건 정리.');
      }
      messages.add(
        '${result.character.age}세 (${result.ageBand.label}) · 신규 사건 ${result.newEvents.length}건.',
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(messages.join(' '))),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('다음 해 진행 중 오류: $error')),
      );
    }
  }

  List<WeeklyActivityOption> _buildWeeklyOptions(
    Character character,
    GameContentBundle content,
  ) {
    final options = <WeeklyActivityOption>[];

    // 1. 아카데미 학기 중: 선택한 시간표 수업 / 방학 중: 집중 활동
    if (character.academyPhase == AcademyPhase.enrolled) {
      if (character.academyTerm.isBreak) {
        final chosenBreak = character.activeBreakActivityId == null
            ? null
            : _academyService.findBreakActivity(
                character.activeBreakActivityId!,
              );
        if (chosenBreak != null) {
          options.add(
            WeeklyActivityOption(
              id: chosenBreak.id,
              title: chosenBreak.title,
              description: chosenBreak.description,
              type: WeeklyActivityType.breakFocus,
              durationDays: 4,
              primaryStat: chosenBreak.focusStat,
              successChance: 0.65,
              passionDelta: -GameConfig.passionCostPerCourse,
              codexHintId: chosenBreak.codexTargetId,
              codexHintCategory: chosenBreak.codexTargetCategory,
              goldRewardOnSuccess: chosenBreak.goldBonus,
            ),
          );
        }
      } else {
        options.addAll(
          _weeklyService.buildCourseOptions(character, _academyService),
        );
        // 수업 외 교수 질문·민원 해결·사교·동아리·아르바이트·휴식 확장 교내 활동 추가
        options.addAll(_weeklyService.buildAcademyCampusOptions(character));
      }
      // 해금 조건을 충족한 아카데미 스토리 단계를 이번 주 일정 선택지에 통합한다.
      // (별도 무료 버튼 대신 시간과 열정을 소모해 수업·사교·휴식과 경쟁)
      for (final entry in _academyStoryService.availableStagesFor(character)) {
        final stepLabel = '${entry.stageIndex + 1}/${entry.track.stages.length}단계';
        final titleBadge = entry.track.grantTitleName == null
            ? entry.track.category.label
            : '${entry.track.category.label} · 목표 칭호: ${entry.track.grantTitleName}';
        options.add(
          WeeklyActivityOption(
            id: 'acad_story_${entry.track.id}_${entry.stageIndex}',
            title: '${entry.track.title} ($stepLabel) — ${entry.stage.title}',
            description: '[$titleBadge] ${entry.track.effectSummary}',
            type: WeeklyActivityType.academyStory,
            durationDays: entry.stage.durationDays,
            passionDelta: -entry.stage.passionCost,
            linkedStoryTrackId: entry.track.id,
            linkedStoryStageIndex: entry.stageIndex,
          ),
        );
      }
    } else {
      // 2. 졸업 후(및 전직 진행 중): 성장 활동 (선택 시 일상 이벤트 배타)
      options.addAll(WeeklySimulationService.standardGrowthActivities);
    }

    // 올해의 이벤트 목록(필수/이월/일반)은 별도 상단·하단 메뉴에서 직접 선택하므로
    // 이번 주 일정 선택에 중복 노출하지 않는다.
    return options;
  }

  Future<void> _openAcademyStoryStage(
    AcademyStoryTrack track,
    int stageIndex,
    AcademyStoryStage stage,
  ) async {
    final character = _character;
    final content = _content;
    if (character == null || content == null) return;

    final chosen = await showDialog<AcademyStoryChoice>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF191C2B),
        title: Text(
          '${track.category.label} (${stageIndex + 1}/${track.stages.length}단계) · ${stage.title}',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${track.title}\n\n${stage.description}',
                style: const TextStyle(
                  color: Color(0xFFD4C9B5),
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 14),
              ...stage.choices.map((choice) {
                final hasCheck =
                    choice.checkStat != null && choice.checkThreshold != null;
                final pct = hasCheck
                    ? (_academyStoryService.calculateChoiceChance(
                                character,
                                choice,
                              ) *
                              100)
                          .round()
                    : null;
                final btnLabel = hasCheck
                    ? '${choice.label} (${choice.checkStat!.shortLabel} 판정 $pct%)'
                    : choice.label;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(dialogContext).pop(choice),
                      style: OutlinedButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        side: const BorderSide(color: Color(0xFFB99B61)),
                        foregroundColor: const Color(0xFFE8DCC3),
                      ),
                      child: Text(btnLabel),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('닫기'),
          ),
        ],
      ),
    );
    if (chosen == null || !mounted) return;

    final passed = _academyStoryService.resolveChoiceCheck(character, chosen);
    final lastDays = Map<String, int>.from(character.academyStoryLastDay)
      ..[track.id] = character.totalDaysElapsed;

    if (!passed) {
      final failedUpdated = character.copyWith(
        passion: (character.passion - 5).clamp(
          GameConfig.minPassion,
          GameConfig.maxPassion,
        ),
        academyStoryLastDay: lastDays,
      );
      await _saveRepository.saveCurrentCharacter(failedUpdated);
      if (!mounted) return;
      setState(() => _character = failedUpdated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '판정 실패! ${chosen.failureText ?? '조건을 더 키워 나중에 재도전하세요.'} (열정 -5)',
          ),
        ),
      );
      return;
    }

    var stats = character.stats;
    for (final entry in chosen.statDeltas.entries) {
      stats = stats.addDelta(entry.key, entry.value);
    }
    final relationships = Map<String, int>.from(character.relationships);
    if (chosen.relationshipTarget != null) {
      var delta = chosen.relationshipDelta;
      if (delta > 0 &&
          character.academyTitles.contains('title_popular_student')) {
        delta += 1;
      }
      relationships[chosen.relationshipTarget!] =
          (relationships[chosen.relationshipTarget!] ?? 0) + delta;
    }

    final steps = Map<String, int>.from(character.academyStorySteps);
    final nextStep = stageIndex + 1;
    steps[track.id] = nextStep;
    final titles = Set<String>.from(character.academyTitles);
    final flags = Set<String>.from(character.flags);
    String? titleEarnedNotice;
    if (track.grantTitleId != null &&
        nextStep >= track.stages.length &&
        titles.add(track.grantTitleId!)) {
      flags.add('academy_${track.grantTitleId!}');
      titleEarnedNotice =
          ' · 모든 단계 완수! 졸업 칭호 [${track.grantTitleName}] 획득!';
    } else if (nextStep < track.stages.length) {
      titleEarnedNotice =
          ' · 진행도 ($nextStep/${track.stages.length}단계 완료 — 다음 단계 조건을 채워 보세요)';
    }

    var account = await _saveRepository.loadAccountProgress();
    var codexEarned = 0;
    if (chosen.codexId != null && chosen.codexCategory != null) {
      final def = content.findCodexDefinition(chosen.codexId!);
      final outcome = _codexService.unlockOrAdvanceWithReward(
        account: account,
        entryId: chosen.codexId!,
        category: CodexCategory.fromId(chosen.codexCategory!),
        discoverer: character,
        historyNote: '${character.age}세 아카데미 스토리 [${stage.title}]',
        advanceIfUnlocked: true,
        definition: def,
      );
      account = outcome.account;
      codexEarned = outcome.currencyEarned;
    }

    final updated = character.copyWith(
      stats: stats,
      gold: (character.gold + chosen.goldDelta).clamp(0, 999999),
      socialStatus: character.socialStatus + chosen.socialDelta,
      passion: (character.passion + chosen.passionDelta).clamp(
        GameConfig.minPassion,
        GameConfig.maxPassion,
      ),
      relationships: relationships,
      academyStorySteps: steps,
      academyStoryLastDay: lastDays,
      academyTitles: titles,
      flags: flags,
      codexCurrencyEarned: character.codexCurrencyEarned + codexEarned,
    );
    await _saveRepository.saveCurrentCharacter(updated);
    await _saveRepository.saveAccountProgress(account);
    if (!mounted) return;
    setState(() {
      _character = updated;
      _account = account;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${chosen.resultText}${titleEarnedNotice ?? ''}'
          '${codexEarned > 0 ? ' (도감 완성 +$codexEarned)' : ''}',
        ),
      ),
    );
  }

  Future<void> _openGraduationCeremony() async {
    final character = _character;
    if (character == null) return;
    final eval = _academyStoryService.evaluateGraduation(character);

    final selectedCareer = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF191C2B),
        title: const Text(
          '에테르니아 왕립 아카데미 졸업식',
          style: TextStyle(
            color: Color(0xFFB99B61),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '최종 학업 순위: ${eval.academicRank} (평균 ${eval.averageScore.toStringAsFixed(1)}점)',
                style: const TextStyle(
                  color: Color(0xFFE8DCC3),
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              if (eval.titles.isEmpty)
                const Text(
                  '보유 졸업 칭호: 없음',
                  style: TextStyle(color: Color(0xFFB9B2A5), fontSize: 12),
                )
              else ...[
                Text(
                  '획득한 졸업 칭호 (${eval.titles.length}개)',
                  style: const TextStyle(
                    color: Color(0xFF8CC59A),
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                ...eval.titles.map(
                  (t) => Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      '• [${t.name}] ${t.effectSummary}',
                      style: const TextStyle(
                        color: Color(0xFFD4C9B5),
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                eval.farewellText,
                style: const TextStyle(
                  color: Color(0xFFB9B2A5),
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '첫 번째 진로를 선택하세요',
                style: TextStyle(
                  color: Color(0xFFE8DCC3),
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              for (final career in const [
                ('royal', '왕실 · 기관 추천 입문 (지위 +1)'),
                ('guild', '모험가 길드 활동 시작 (골드 +30G)'),
                ('merchant', '상단 · 사교계 진출 (열정 +10 · 골드 +20G)'),
                ('free', '자유로운 방랑과 수련 (전 능력치 +0.3)'),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () =>
                          Navigator.of(dialogContext).pop(career.$1),
                      style: OutlinedButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        side: const BorderSide(color: Color(0xFFB99B61)),
                        foregroundColor: const Color(0xFFE8DCC3),
                      ),
                      child: Text(career.$2, style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (selectedCareer == null || !mounted) return;

    final newTitles = {
      ...character.academyTitles,
      ...eval.titles.map((t) => t.id),
    };
    var stats = character.stats;
    var gold = character.gold + eval.valedictorianBonusGold;
    var social = character.socialStatus + eval.valedictorianBonusSocial;
    var passion = character.passion;
    final flags = Set<String>.from(character.flags)
      ..add('career_$selectedCareer')
      ..addAll(newTitles.map((id) => 'academy_$id'));

    switch (selectedCareer) {
      case 'royal':
        social += 1;
      case 'guild':
        gold += 30;
      case 'merchant':
        gold += 20;
        passion = (passion + 10).clamp(
          GameConfig.minPassion,
          GameConfig.maxPassion,
        );
      case 'free':
        for (final s in StatType.values) {
          stats = stats.addDelta(s, 0.3);
        }
    }

    final updated = character.copyWith(
      stats: stats,
      gold: gold,
      socialStatus: social,
      passion: passion,
      academyTitles: newTitles,
      flags: flags,
      isAcademyTopGraduate:
          character.isAcademyTopGraduate ||
          newTitles.contains('title_valedictorian'),
      graduationCeremonyDone: true,
    );
    await _saveRepository.saveCurrentCharacter(updated);
    if (!mounted) return;
    setState(() => _character = updated);
  }

  void _toggleWeeklyActivity(WeeklyActivityOption option) {
    setState(() {
      final idx = _selectedActivities.indexWhere((a) => a.id == option.id);
      if (idx >= 0) {
        _selectedActivities.removeAt(idx);
        return;
      }
      if (_weeklyService.canSelectTogether(_selectedActivities, option)) {
        _selectedActivities.add(option);
      }
    });
  }

  Future<void> _confirmTimetable() async {
    final character = _character;
    if (character == null || _draftTimetableIds.isEmpty) return;
    final updated = character.copyWith(
      timetableTermKey: character.termKey,
      timetableCourseIds: List<String>.from(_draftTimetableIds),
    );
    await _saveRepository.saveCurrentCharacter(updated);
    if (!mounted) return;
    setState(() {
      _character = updated;
      _draftTimetableIds.clear();
      _selectedActivities.clear();
    });
  }

  Future<void> _confirmBreakActivity() async {
    final character = _character;
    if (character == null || _draftBreakActivityId == null) return;
    final updated = character.copyWith(
      timetableTermKey: character.termKey,
      activeBreakActivityId: _draftBreakActivityId,
    );
    await _saveRepository.saveCurrentCharacter(updated);
    if (!mounted) return;
    setState(() {
      _character = updated;
      _draftBreakActivityId = null;
      _selectedActivities.clear();
    });
  }

  Future<void> _openFestivalDialog(AcademyFestivalEvent festival) async {
    final character = _character;
    final content = _content;
    if (character == null || content == null) return;

    final chosen = await showDialog<AcademyFestivalChoice>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF191C2B),
        title: Text(festival.title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                festival.description,
                style: const TextStyle(
                  color: Color(0xFFD4C9B5),
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 14),
              ...festival.choices.map(
                (choice) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(dialogContext).pop(choice),
                      style: OutlinedButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        side: const BorderSide(color: Color(0xFFB99B61)),
                        foregroundColor: const Color(0xFFE8DCC3),
                      ),
                      child: Text(choice.label),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null || !mounted) return;

    var stats = character.stats;
    for (final entry in chosen.statDeltas.entries) {
      stats = stats.addDelta(entry.key, entry.value);
    }
    final relationships = Map<String, int>.from(character.relationships);
    if (chosen.relationshipTarget != null) {
      relationships[chosen.relationshipTarget!] =
          (relationships[chosen.relationshipTarget!] ?? 0) +
          chosen.relationshipDelta;
    }

    var account = await _saveRepository.loadAccountProgress();
    var codexEarned = 0;
    if (chosen.codexId != null && chosen.codexCategory != null) {
      final def = content.findCodexDefinition(chosen.codexId!);
      final outcome = _codexService.unlockOrAdvanceWithReward(
        account: account,
        entryId: chosen.codexId!,
        category: CodexCategory.fromId(chosen.codexCategory!),
        discoverer: character,
        historyNote: '${character.age}세 ${festival.title}',
        advanceIfUnlocked: true,
        definition: def,
      );
      account = outcome.account;
      codexEarned = outcome.currencyEarned;
    }

    final key = '${character.age}_${character.month}';
    final updated = character.copyWith(
      stats: stats,
      gold: (character.gold + chosen.goldDelta).clamp(0, 999999),
      socialStatus: character.socialStatus + chosen.socialDelta,
      relationships: relationships,
      codexCurrencyEarned: character.codexCurrencyEarned + codexEarned,
      triggeredSeasonEventKeys: [...character.triggeredSeasonEventKeys, key],
    );
    await _saveRepository.saveCurrentCharacter(updated);
    await _saveRepository.saveAccountProgress(account);
    if (!mounted) return;
    setState(() {
      _character = updated;
      _account = account;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${chosen.resultText}${codexEarned > 0 ? ' (도감 완성 +$codexEarned)' : ''}',
        ),
      ),
    );
  }

  Future<void> _handleMandatoryPromotionStart() async {
    final character = _character;
    if (character == null) return;
    final path = _promotionService.pathForClass(character.classId);
    if (path == null) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF191C2B),
        title: Text('필수 전직 사건 · ${path.questTitle}'),
        content: Text(
          '${path.mentorName}\n\n${path.introText}\n\n'
          '※ 이 사건은 거부하거나 보류할 수 없습니다.',
          style: const TextStyle(
            color: Color(0xFFD4C9B5),
            fontSize: 13,
            height: 1.5,
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB99B61),
              foregroundColor: const Color(0xFF10121B),
            ),
            child: const Text('사명을 받아들인다'),
          ),
        ],
      ),
    );

    final updated = _promotionService.startPromotionQuest(character);
    await _saveRepository.saveCurrentCharacter(updated);
    if (!mounted) return;
    setState(() {
      _character = updated;
    });
  }

  Future<void> _handleMandatoryPromotionComplete() async {
    final character = _character;
    if (character == null) return;
    final path = _promotionService.pathForClass(character.classId);
    if (path == null) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF191C2B),
        title: Text('전직 달성 · ${path.promotedClassName}'),
        content: Text(
          '${path.completionText}\n\n보너스: ${path.bonusSummary}',
          style: const TextStyle(
            color: Color(0xFFD4C9B5),
            fontSize: 13,
            height: 1.5,
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB99B61),
              foregroundColor: const Color(0xFF10121B),
            ),
            child: const Text('전직 확정'),
          ),
        ],
      ),
    );

    final updated = _promotionService.completePromotion(character);
    await _saveRepository.saveCurrentCharacter(updated);
    if (!mounted) return;
    setState(() {
      _character = updated;
    });
  }

  void _startSelectedWeek() {
    final character = _character;
    if (character == null || _isBusy) return;
    final plan = _weeklyService.simulateWeek(
      character: character,
      chosenActivities: List<WeeklyActivityOption>.from(_selectedActivities),
    );
    setState(() {
      _activeWeekPlan = plan;
    });
  }

  Future<void> _finishWeekPlan(
    WeeklySimulationPlan plan,
    List<MicroEventChoice> microChoices,
  ) async {
    final character = _character;
    final content = _content;
    if (character == null || content == null) return;

    var stats = character.stats;
    var gold = character.gold;
    var social = character.socialStatus;
    var passion = character.passion;
    final inventory = List<String>.from(character.inventory);
    final relationships = Map<String, int>.from(character.relationships);
    final flags = Set<String>.from(character.flags);
    final hasPopular = character.academyTitles.contains('title_popular_student');
    var account = await _saveRepository.loadAccountProgress();
    var earnedCodexCurrency = 0;
    final codexNotes = <String>[];

    void applyRelDeltas(Map<String, int> deltas) {
      for (final entry in deltas.entries) {
        var delta = entry.value;
        if (delta > 0 && hasPopular) delta += 1;
        relationships[entry.key] = (relationships[entry.key] ?? 0) + delta;
      }
    }

    for (final step in plan.steps) {
      for (final entry in step.statDeltas.entries) {
        stats = stats.addDelta(entry.key, entry.value);
      }
      gold = (gold + step.goldDelta).clamp(0, 999999);
      social += step.socialDelta;
      passion = (passion + step.passionDelta).clamp(
        GameConfig.minPassion,
        GameConfig.maxPassion,
      );
      applyRelDeltas(step.relationshipDeltas);
      flags.addAll(step.flagsToSet);
      if (step.codexHintId != null && step.codexHintCategory != null) {
        final def = content.findCodexDefinition(step.codexHintId!);
        final outcome = _codexService.unlockOrAdvanceWithReward(
          account: account,
          entryId: step.codexHintId!,
          category: CodexCategory.fromId(step.codexHintCategory!),
          discoverer: character,
          historyNote: '${character.age}세 ${step.month}월 ${step.day}일 ${step.activityTitle}',
          advanceIfUnlocked: true,
          definition: def,
        );
        account = outcome.account;
        if (outcome.currencyEarned > 0) {
          earnedCodexCurrency += outcome.currencyEarned;
          codexNotes.add(
            '도감 완성 [${def?.title ?? step.codexHintId}] +${outcome.currencyEarned}',
          );
        }
      }
    }

    for (final mc in microChoices) {
      for (final entry in mc.statDeltas.entries) {
        stats = stats.addDelta(entry.key, entry.value);
      }
      gold = (gold + mc.goldDelta).clamp(0, 999999);
      social += mc.socialDelta;
      passion = (passion + mc.passionDelta).clamp(
        GameConfig.minPassion,
        GameConfig.maxPassion,
      );
      applyRelDeltas(mc.relationshipDeltas);
      flags.addAll(mc.flagsToSet);
      if (mc.codexId != null && mc.codexCategory != null) {
        final def = content.findCodexDefinition(mc.codexId!);
        final outcome = _codexService.unlockOrAdvanceWithReward(
          account: account,
          entryId: mc.codexId!,
          category: CodexCategory.fromId(mc.codexCategory!),
          discoverer: character,
          historyNote: '${character.age}세 수업·일정 중 인연',
          advanceIfUnlocked: true,
          definition: def,
        );
        account = outcome.account;
        if (outcome.currencyEarned > 0) {
          earnedCodexCurrency += outcome.currencyEarned;
          codexNotes.add(
            '도감 완성 [${def?.title ?? mc.codexId}] +${outcome.currencyEarned}',
          );
        }
      }
      if (mc.itemAdd != null) {
        inventory.add(mc.itemAdd!);
      }
    }

    var updated = character.copyWith(
      age: plan.endAge,
      month: plan.endMonth,
      day: plan.endDay,
      stats: stats,
      gold: gold,
      socialStatus: social,
      passion: passion,
      inventory: inventory,
      relationships: relationships,
      flags: flags,
      codexCurrencyEarned: character.codexCurrencyEarned + earnedCodexCurrency,
      clearLastSeasonBanner: !plan.enteredMarchNewYear,
    );

    var crossedYear = plan.crossedYearBoundary;
    var enteredMarch = plan.enteredMarchNewYear;
    String? burnoutNotice;

    // 번아웃(열정 20 이하) 발동 시 한 달(30일)을 통째로 날리고 시험 결시 처리!
    if (updated.passion <= GameConfig.burnoutPassionThreshold) {
      final penalty = _weeklyService.applyBurnoutPenalty(updated);
      updated = penalty.character.copyWith(
        flags: updated.academyPhase == AcademyPhase.enrolled
            ? {...penalty.character.flags, 'academy_experienced_failure'}
            : penalty.character.flags,
      );
      crossedYear = crossedYear || penalty.crossedYearBoundary;
      enteredMarch = enteredMarch || penalty.enteredMarchNewYear;
      final examLine = penalty.failedExamTitles.isEmpty
          ? ''
          : '\n결시로 망친 시험: ${penalty.failedExamTitles.join(', ')}';
      burnoutNotice =
          '열정이 ${GameConfig.burnoutPassionThreshold} 이하로 떨어져 번아웃에 빠졌습니다!\n'
          '아무것도 하지 못한 채 한 달(30일)을 통째로 흘려보냈습니다.$examLine\n'
          '(휴식 후 열정이 ${GameConfig.burnoutRecoveredPassion}로 회복되었습니다.)';
    }

    if (crossedYear) {
      // 연도 전환 시 아카데미 졸업 판정, 노화 및 자연사 판정, 새 이벤트 추첨 수행
      var academyPhase = updated.academyPhase;
      var isTopGrad = updated.isAcademyTopGraduate;
      if (academyPhase == AcademyPhase.enrolled &&
          updated.age > GameConfig.academyEndAge) {
        academyPhase = AcademyPhase.graduated;
        isTopGrad =
            updated.stats.total >= GameConfig.academyTopGraduateStatSumThreshold ||
            (updated.flags.contains('academy_exam_completed') &&
                updated.socialStatus >= GameConfig.academyTopGraduateMinStatus);
      }
      updated = updated.copyWith(
        academyPhase: academyPhase,
        isAcademyTopGraduate: isTopGrad,
      );

      final aging = _agingService.applyAnnualAging(updated);
      updated = aging.character;
      _lastAgingSummary =
          '${updated.age}세 ${aging.ageBand.label} 변화 반영 완료 (몬스터 위협 배율 ×${MonsterDefinition.ageScaleFactor(updated.age).toStringAsFixed(2)})';

      if (aging.naturalDeathOccurred) {
        final endingResult = _runEndingService.finalizeRun(
          character: updated,
          account: account,
          finalStatus: RunStatus.died,
          race: content.findRace(updated.raceId),
          characterClass: content.findClass(updated.classId),
          relationshipNameMap: _buildRelationshipNames(content),
          customChronicleLine:
              '${updated.age}세에 오랜 세월을 뒤로하고 평온히 눈을 감았다.',
        );
        await _saveRepository.saveAccountProgress(endingResult.account);
        await _saveRepository.clearCurrentCharacter();
        if (!mounted) return;
        context.go(AppRouter.runSummaryPath, extra: endingResult);
        return;
      }

      // 새 연도의 신규 이벤트 추첨
      final schedule = _eventScheduler.selectEventsForYear(
        character: updated,
        eventPool: content.events,
        accountFlags: account.unlockedStoryFlags,
        codexCount: account.codex.length,
        totalRuns: account.totalRuns,
      );
      final newStates = schedule.selectedEvents.map((event) {
        return CharacterEventState(
          eventId: event.eventId,
          status: event.deferrable
              ? EventStatus.deferrable
              : EventStatus.requiredPending,
          appearedAtAge: updated.age,
          deadline: event.deferrable && event.maxDefer != null
              ? updated.age + event.maxDefer!
              : null,
        );
      }).toList();
      final remainingFollowUps = List<String>.from(updated.pendingFollowUpIds)
        ..removeWhere(schedule.consumedFollowUpIds.contains);
      updated = updated.copyWith(
        eventStates: [...updated.eventStates, ...newStates],
        pendingFollowUpIds: remainingFollowUps,
      );
    }

    if (enteredMarch && updated.academyPhase == AcademyPhase.enrolled) {
      updated = updated.copyWith(
        lastSeasonBanner: _academyService.newSchoolYearBanner(
          updated.academyYear,
        ),
      );
    }

    await _saveRepository.saveCurrentCharacter(updated);
    await _saveRepository.saveAccountProgress(account);
    if (!mounted) return;

    setState(() {
      _character = updated;
      _account = account;
      _activeWeekPlan = null;
      _selectedActivities.clear();
    });

    if (burnoutNotice != null && mounted) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: const Color(0xFF28171B),
          title: const Text(
            '번아웃 발생! (한 달 손실)',
            style: TextStyle(color: Color(0xFFFF8787)),
          ),
          content: Text(
            burnoutNotice!,
            style: const TextStyle(color: Color(0xFFE8DCC3), height: 1.5),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFD97757),
                foregroundColor: const Color(0xFF10121B),
              ),
              child: const Text('확인'),
            ),
          ],
        ),
      );
    }

    if (codexNotes.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(codexNotes.join(' · '))),
      );
    }

    // 이번 주 일정에 포함했던 아카데미 스토리 단계가 있다면 타임라인 종료 후 진행
    for (final storyRef in plan.linkedAcademyStories) {
      if (!mounted || _character == null) return;
      final found = _academyStoryService.findStage(
        storyRef.trackId,
        storyRef.stageIndex,
      );
      if (found == null) continue;
      await _openAcademyStoryStage(
        found.track,
        storyRef.stageIndex,
        found.stage,
      );
    }

    // 이번 주에 포함했던 실제 이벤트(선택지/전투 포함)가 있다면 즉시 열어 진행
    for (final eventId in plan.linkedEventIds) {
      if (!mounted || _character == null) return;
      final stateIdx = _character!.eventStates.indexWhere(
        (s) => s.eventId == eventId && s.isPending,
      );
      if (stateIdx < 0) continue;
      final def = content.findEvent(eventId);
      if (def == null) continue;
      await _openEvent(_character!.eventStates[stateIdx], def);
    }
  }

  Map<String, String> _buildRelationshipNames(GameContentBundle content) {
    return {
      for (final entry in content.codex) entry.entryId: entry.title,
    };
  }

  String _formatAgingSummary(YearAdvanceResult result) {
    final parts = StatType.values.map((stat) {
      final delta = result.statDeltas[stat] ?? 0;
      final sign = delta >= 0 ? '+' : '';
      return '${stat.shortLabel} $sign${delta.toStringAsFixed(2)}';
    }).join(' · ');
    return '${result.character.age}세 ${result.ageBand.label}: $parts';
  }

  Future<void> _confirmRetirement() async {
    final character = _character;
    final content = _content;
    if (character == null || content == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF191C2B),
        title: const Text('은퇴하시겠습니까?'),
        content: const Text(
          '현재 인생이 은퇴로 종료됩니다.\n'
          '은퇴한 캐릭터는 일반 보관함에 등록되지 않으며, 도감 해금 기록은 유지됩니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('은퇴하기'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final account = await _saveRepository.loadAccountProgress();
    final endingResult = _runEndingService.finalizeRun(
      character: character,
      account: account,
      finalStatus: RunStatus.retired,
      race: content.findRace(character.raceId),
      characterClass: content.findClass(character.classId),
    );
    await _saveRepository.saveAccountProgress(endingResult.account);
    await _saveRepository.clearCurrentCharacter();
    if (!mounted) return;
    context.go(AppRouter.runSummaryPath, extra: endingResult);
  }

  void _showCharacterStatusDialog() {
    final character = _character;
    final content = _content;
    if (character == null || content == null) return;

    final raceName = content.findRace(character.raceId)?.name ?? character.raceId;
    final baseClassName =
        content.findClass(character.classId)?.name ?? character.classId;
    final promotedTitle = _promotionService.promotedTitleFor(
      character.promotedClassId,
    );
    final className = promotedTitle.isEmpty
        ? baseClassName
        : '$promotedTitle ($baseClassName)';
    final traitNames = character.traitIds
        .map((id) => content.findTrait(id)?.name ?? id)
        .join(', ');

    showDialog<void>(
      context: dialogContextOrContext(context),
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF191C2B),
        title: Text('${character.name} · ${character.age}세'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$raceName · $className · ${character.academyPhase.label}'),
              const SizedBox(height: 6),
              Text('특성: $traitNames'),
              Text('골드: ${character.gold} · 사회적 지위: ${character.socialStatus} · 열정: ${character.passion}/100'),
              if (character.reportCards.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '역대 학기 성적: ${character.reportCards.map((c) => '${c.academyYear}학년 ${c.termLabel} ${c.grade}').join(', ')}',
                  style: const TextStyle(color: Color(0xFF8CC59A)),
                ),
              ],
              if (character.academyTitles.isNotEmpty) ...[
                const Divider(height: 18, color: Colors.white12),
                const Text(
                  '보유 졸업 칭호',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFB99B61),
                  ),
                ),
                const SizedBox(height: 4),
                ...character.academyTitles.map((id) {
                  final info = AcademyStoryService.titleCatalog[id];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      info == null
                          ? '• $id'
                          : '• [${info.name}] ${info.effectSummary}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFD4C9B5),
                      ),
                    ),
                  );
                }),
              ],
              const Divider(height: 18, color: Colors.white12),
              const Text(
                '인물 호감도',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFB99B61),
                ),
              ),
              const SizedBox(height: 4),
              if (character.relationships.isEmpty)
                const Text(
                  '아직 인연을 맺은 인물이 없습니다.',
                  style: TextStyle(fontSize: 12, color: Colors.white54),
                )
              else
                ...((character.relationships.entries.toList()
                      ..sort((a, b) => b.value.compareTo(a.value)))
                    .map((entry) {
                      final npcName =
                          _buildRelationshipNames(content)[entry.key] ??
                          entry.key;
                      final val = entry.value;
                      final bondLabel = val >= 6
                          ? '매우 친밀'
                          : val >= 3
                          ? '우호적'
                          : val > 0
                          ? '아는 사이'
                          : '서먹함';
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                npcName,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFFE8DCC3),
                                ),
                              ),
                            ),
                            Text(
                              '$bondLabel ($val)',
                              style: TextStyle(
                                fontSize: 12,
                                color: val >= 3
                                    ? const Color(0xFF8CC59A)
                                    : val > 0
                                    ? const Color(0xFFB99B61)
                                    : const Color(0xFFD97757),
                              ),
                            ),
                          ],
                        ),
                      );
                    })),
              if (character.inventory.isNotEmpty)
                Text(
                  '소지품: ${character.inventory.map((id) => GameConfig.reviveItemLabels[id] ?? id).join(', ')}',
                ),
              const Divider(height: 20, color: Colors.white12),
              ...StatType.values.map((stat) {
                final isMain = character.isMainStat(stat);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Text(
                        '${stat.label} (${stat.shortLabel})${isMain ? ' ★' : ''}',
                        style: TextStyle(
                          color: isMain
                              ? const Color(0xFFB99B61)
                              : const Color(0xFFD4C9B5),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${character.stats.getDisplayValue(stat)} (${character.stats.getValue(stat).toStringAsFixed(1)})',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _confirmRetirement();
            },
            child: const Text(
              '은퇴하기',
              style: TextStyle(color: Color(0xFFD97757)),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('닫기'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final character = _character;
    final content = _content;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          character == null
              ? '진행'
              : '${character.age}세 ${character.formattedDate}',
        ),
        leading: IconButton(
          icon: const Icon(Icons.home_outlined),
          tooltip: '타이틀로',
          onPressed: () => context.go(AppRouter.titlePath),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.menu_book_outlined),
            tooltip: '도감',
            onPressed: () => context.push(AppRouter.codexPath),
          ),
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: '캐릭터 정보',
            onPressed: character == null ? null : _showCharacterStatusDialog,
          ),
          IconButton(
            icon: const Icon(Icons.history_edu_outlined),
            tooltip: '연대기',
            onPressed: () => context.push(AppRouter.chroniclePath),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF1A1D2D),
              Color(0xFF10121B),
              Color(0xFF0A0C12),
            ],
          ),
        ),
        child: SafeArea(child: _buildBody(character, content)),
      ),
    );
  }

  Widget _buildBody(Character? character, GameContentBundle? content) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
        ),
      );
    }
    if (character == null || content == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final raceName = content.findRace(character.raceId)?.name ?? character.raceId;
    final baseClassName =
        content.findClass(character.classId)?.name ?? character.classId;
    final promotedTitle = _promotionService.promotedTitleFor(
      character.promotedClassId,
    );
    final className = promotedTitle.isEmpty
        ? baseClassName
        : '$promotedTitle ($baseClassName)';
    final canAdvanceYear = !character.hasUnresolvedRequiredEvents && !_isBusy;
    final latestChronicle = character.chronicle.isNotEmpty
        ? character.chronicle.last.narrativeText
        : '';

    // 주간 타임라인 재생 중이면 전투씬처럼 하루씩 출력
    if (_activeWeekPlan != null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: WeeklyTimelineView(
              characterName: character.name,
              plan: _activeWeekPlan!,
              onFinish: (microChoices) =>
                  _finishWeekPlan(_activeWeekPlan!, microChoices),
            ),
          ),
        ),
      );
    }

    final needsPromotionStart = _promotionService.shouldStartPromotionQuest(
      character,
    );
    final needsPromotionComplete = _promotionService.isReadyToCompletePromotion(
      character,
    );
    final pendingExam = _academyService.pendingExamFor(character);
    final pendingReport = _academyService.pendingReportCardFor(character);
    final pendingFestival = _academyService.pendingFestivalFor(character);
    final weeklyOptions = _buildWeeklyOptions(character, content);
    final usedDays = _selectedActivities.fold<int>(
      0,
      (sum, a) => sum + a.durationDays,
    );
    final requiredEvents = character.eventStates
        .where((e) => e.status == EventStatus.requiredPending && e.appearedAtAge <= character.age)
        .toList();
    final optionalDeferredEvents = character.deferredEvents
        .where((e) => e.status != EventStatus.requiredPending)
        .toList();
    final optionalYearEvents = character.currentYearEvents
        .where((e) => e.status != EventStatus.requiredPending)
        .toList();
    final lockedStoryTeasers = _academyStoryService.lockedStageTeasers(character);
    final needsGraduationCeremony =
        character.academyPhase == AcademyPhase.graduated &&
        !character.graduationCeremonyDone;

    final canStartWeek =
        !character.needsTimetableSelection &&
        !character.needsBreakChoice &&
        pendingExam == null &&
        pendingReport == null &&
        !needsPromotionStart &&
        !needsPromotionComplete &&
        !needsGraduationCeremony &&
        requiredEvents.isEmpty &&
        !_isBusy;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _CharacterSummaryBanner(
                      character: character,
                      raceName: raceName,
                      className: className,
                      lastAgingSummary: _lastAgingSummary,
                      promotionStatusText:
                          _promotionService.describeQuestProgress(character),
                    ),
                    if (character.lastSeasonBanner != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF282218),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFB99B61)),
                        ),
                        child: Text(
                          character.lastSeasonBanner!,
                          style: const TextStyle(
                            color: Color(0xFFE8DCC3),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    if (needsPromotionStart) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2B1C1F),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFD97757)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '필수 전직 사건 도착 (거부 불가)',
                              style: TextStyle(
                                color: Color(0xFFD97757),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              '직업의 선배가 당신을 찾아와 전직 임무를 맡기려 합니다.',
                              style: TextStyle(
                                color: Color(0xFFD4C9B5),
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 10),
                            FilledButton(
                              onPressed: _handleMandatoryPromotionStart,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFD97757),
                                foregroundColor: const Color(0xFF10121B),
                              ),
                              child: const Text('전직 사명 확인'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (needsPromotionComplete) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E2920),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF8CC59A)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '전직 임무 완수!',
                              style: TextStyle(
                                color: Color(0xFF8CC59A),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              '모든 전직 조건을 달성했습니다. 지금 서임식을 진행하세요.',
                              style: TextStyle(
                                color: Color(0xFFD4C9B5),
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 10),
                            FilledButton(
                              onPressed: _handleMandatoryPromotionComplete,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF8CC59A),
                                foregroundColor: const Color(0xFF10121B),
                              ),
                              child: const Text('전직 서임식 진행'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (pendingReport != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1F2738),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFB99B61)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${pendingReport.academyYear}학년 ${pendingReport.termLabel} 성적표가 도착했습니다!',
                              style: const TextStyle(
                                color: Color(0xFFB99B61),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              '중간·기말고사 결과와 직업 주/보조 능력치를 합산한 학기 등급(A+~F)을 확인하세요.',
                              style: TextStyle(
                                color: Color(0xFFD4C9B5),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 10),
                            FilledButton(
                              onPressed: () async {
                                final card = _academyService
                                    .calculateReportCard(
                                      character: character,
                                      reportKey: pendingReport.reportKey,
                                      academyYear: pendingReport.academyYear,
                                      termLabel: pendingReport.termLabel,
                                      midScore: pendingReport.midScore,
                                      finalExamScore:
                                          pendingReport.finalExamScore,
                                    );
                                final updated = character.copyWith(
                                  gold: character.gold + card.goldDelta,
                                  socialStatus:
                                      character.socialStatus + card.socialDelta,
                                  passion: (character.passion +
                                          card.passionDelta)
                                      .clamp(
                                        GameConfig.minPassion,
                                        GameConfig.maxPassion,
                                      ),
                                  reportCards: [...character.reportCards, card],
                                  shownReportTermKeys: [
                                    ...character.shownReportTermKeys,
                                    pendingReport.reportKey,
                                  ],
                                );
                                await _saveRepository.saveCurrentCharacter(
                                  updated,
                                );
                                if (!mounted) return;
                                setState(() => _character = updated);
                                await showDialog<void>(
                                  context: context,
                                  builder: (dialogContext) => AlertDialog(
                                    backgroundColor: const Color(0xFF191C2B),
                                    title: Text(
                                      '${card.academyYear}학년 ${card.termLabel} 성적표: ${card.grade}',
                                      style: const TextStyle(
                                        color: Color(0xFFB99B61),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    content: Text(
                                      '중간고사: ${card.midScore}점\n'
                                      '기말고사: ${card.finalExamScore}점\n'
                                      '직업 주/보조 능력치 환산: ${card.statScore}점\n'
                                      '종합 점수: ${card.totalScore.toStringAsFixed(1)}점\n\n'
                                      '${card.comment}\n'
                                      '장학금 ${card.goldDelta >= 0 ? '+' : ''}${card.goldDelta}G · '
                                      '열정 ${card.passionDelta >= 0 ? '+' : ''}${card.passionDelta} · '
                                      '지위 ${card.socialDelta >= 0 ? '+' : ''}${card.socialDelta}',
                                      style: const TextStyle(
                                        color: Color(0xFFE8DCC3),
                                        height: 1.5,
                                      ),
                                    ),
                                    actions: [
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.of(dialogContext).pop(),
                                        child: const Text('확인'),
                                      ),
                                    ],
                                  ),
                                );
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFB99B61),
                                foregroundColor: const Color(0xFF10121B),
                              ),
                              child: const Text('성적표 확인하기'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (pendingExam != null && pendingReport == null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF282032),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFD97757)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '필수 시험 · ${pendingExam.title}',
                              style: const TextStyle(
                                color: Color(0xFFD97757),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              () {
                                final pair = _academyService.examStatsForClass(
                                  character.classId,
                                );
                                return '평가 기준: ${pair.primary.label}(주) · ${pair.secondary.label}(보조) · 현재 열정 ${character.passion}/100';
                              }(),
                              style: const TextStyle(
                                color: Color(0xFFD4C9B5),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 10),
                            FilledButton(
                              onPressed: () async {
                                final eval = _academyService.evaluateExam(
                                  character: character,
                                  examTitle: pendingExam.title,
                                  burnedOut: character.burnedOutExamKeys
                                      .contains(pendingExam.examKey),
                                );
                                final updatedScores = Map<String, int>.from(
                                  character.examScores,
                                )..[pendingExam.examKey] = eval.score;
                                final updatedFlags =
                                    Set<String>.from(character.flags);
                                if (eval.score < 52) {
                                  updatedFlags.add(
                                    'academy_experienced_failure',
                                  );
                                }
                                final updated = character.copyWith(
                                  examScores: updatedScores,
                                  flags: updatedFlags,
                                  passion: (character.passion +
                                          eval.passionDelta)
                                      .clamp(
                                        GameConfig.minPassion,
                                        GameConfig.maxPassion,
                                      ),
                                );
                                await _saveRepository.saveCurrentCharacter(
                                  updated,
                                );
                                if (!mounted) return;
                                setState(() => _character = updated);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(eval.resultSummary)),
                                );
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFD97757),
                                foregroundColor: const Color(0xFF10121B),
                              ),
                              child: Text('${pendingExam.title} 응시'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (character.needsTimetableSelection) ...[
                      const SizedBox(height: 12),
                      _buildTimetableCard(character),
                    ] else if (character.needsBreakChoice) ...[
                      const SizedBox(height: 12),
                      _buildBreakChoiceCard(character),
                    ],
                    if (needsGraduationCeremony) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF282218),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFB99B61)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '왕립 아카데미 졸업식',
                              style: TextStyle(
                                color: Color(0xFFB99B61),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              '학창 시절의 최종 순위와 중복 획득한 졸업 칭호, 졸업 후 첫 진로를 확정하세요.',
                              style: TextStyle(
                                color: Color(0xFFE8DCC3),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 10),
                            FilledButton(
                              onPressed: _openGraduationCeremony,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFB99B61),
                                foregroundColor: const Color(0xFF10121B),
                              ),
                              child: const Text('졸업식 진행하기'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (requiredEvents.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      const _SectionTitle(
                        title: '필수 사건',
                        subtitle: '지금 바로 처리해야 다음 주로 넘어갈 수 있습니다.',
                      ),
                      const SizedBox(height: 8),
                      ...requiredEvents.map((state) {
                        final def = content.findEvent(state.eventId);
                        if (def == null) return const SizedBox.shrink();
                        return _EventCard(
                          character: character,
                          state: state,
                          event: def,
                          isCarriedOver: state.appearedAtAge < character.age,
                          onTap: () => _openEvent(state, def),
                        );
                      }),
                    ],
                    if (pendingFestival != null &&
                        !character.needsTimetableSelection &&
                        !character.needsBreakChoice) ...[
                      const SizedBox(height: 12),
                      Material(
                        color: const Color(0xFF262033),
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _openFestivalDialog(pendingFestival),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFB99B61),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.celebration_rounded,
                                  color: Color(0xFFB99B61),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '이달의 아카데미 행사 · ${pendingFestival.title}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFFE8DCC3),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      const Text(
                                        '눌러서 선택지를 확인하고 행사에 참여하세요.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFFB9B2A5),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (!character.needsTimetableSelection &&
                        !character.needsBreakChoice) ...[
                      const SizedBox(height: 16),
                      _SectionTitle(
                        title:
                            '이번 주 일정 선택 (${_selectedActivities.length}/${GameConfig.maxWeeklyActivities}건 · $usedDays/${GameConfig.daysPerWeek}일)',
                        subtitle:
                            '올해 이벤트와 중복되지 않는 수업·아카데미 스토리·사교·성장·휴식 활동만 표시됩니다.',
                      ),
                      const SizedBox(height: 8),
                      ...weeklyOptions.map((option) {
                        final isSelected = _selectedActivities.any(
                          (a) => a.id == option.id,
                        );
                        final canSelect =
                            isSelected ||
                            _weeklyService.canSelectTogether(
                              _selectedActivities,
                              option,
                            );
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Material(
                            color: isSelected
                                ? const Color(0xFF26231C)
                                : canSelect
                                ? const Color(0xFF171A27)
                                : const Color(0xFF12141E),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: canSelect
                                  ? () => _toggleWeeklyActivity(option)
                                  : null,
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected
                                        ? const Color(0xFFB99B61)
                                        : option.isRequired
                                        ? const Color(0xFFD97757)
                                        : Colors.white12,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            children: [
                                              _TagChip(
                                                label: option.type.label,
                                                color: switch (option.type) {
                                                  WeeklyActivityType.growth =>
                                                    const Color(0xFF8CC59A),
                                                  WeeklyActivityType.longEvent =>
                                                    const Color(0xFFD97757),
                                                  WeeklyActivityType.academyStory =>
                                                    const Color(0xFF8AA4D6),
                                                  WeeklyActivityType.social =>
                                                    const Color(0xFF7FD9FF),
                                                  WeeklyActivityType.rest =>
                                                    const Color(0xFF8CE99A),
                                                  _ => const Color(0xFFB99B61),
                                                },
                                              ),
                                              _TagChip(
                                                label:
                                                    '${option.durationDays}일',
                                              ),
                                              if (option.passionDelta != 0)
                                                _TagChip(
                                                  label:
                                                      '열정 ${option.passionDelta > 0 ? '+' : ''}${option.passionDelta}',
                                                  color: option.passionDelta > 0
                                                      ? const Color(0xFF7FD9FF)
                                                      : const Color(0xFFD97757),
                                                ),
                                              if (option.type ==
                                                      WeeklyActivityType.course ||
                                                  option.type ==
                                                      WeeklyActivityType.growth ||
                                                  option.type ==
                                                      WeeklyActivityType.breakFocus)
                                                _TagChip(
                                                  label:
                                                      '성공률 ${(_weeklyService.effectiveSuccessChance(option.successChance, character.passion) * 100).round()}%',
                                                  color: const Color(0xFFB99B61),
                                                ),
                                              if (option.isRequired)
                                                const _TagChip(
                                                  label: '필수',
                                                  color: Color(0xFFD97757),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            option.title,
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: canSelect
                                                  ? const Color(0xFFE8DCC3)
                                                  : Colors.white38,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            option.description,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: canSelect
                                                  ? const Color(0xFFB9B2A5)
                                                  : Colors.white24,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(
                                      isSelected
                                          ? Icons.check_circle
                                          : Icons.radio_button_unchecked,
                                      color: isSelected
                                          ? const Color(0xFFB99B61)
                                          : Colors.white24,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                      if (lockedStoryTeasers.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF141724),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '잠긴 아카데미 스토리 해금 조건',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF8AA4D6),
                                ),
                              ),
                              const SizedBox(height: 6),
                              ...lockedStoryTeasers.map(
                                (t) => Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text(
                                    '• ${t.track.grantTitleName ?? t.track.title} (${t.stageIndex + 1}/${t.track.stages.length}단계 · ${t.stage.title}): ${t.unmetConditions.join(' · ')}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFFB9B2A5),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 16),
                    if (optionalDeferredEvents.isNotEmpty) ...[
                      const _SectionTitle(
                        title: '이월 이벤트',
                        subtitle: '이전 해에서 보류되어 넘어온 선택 사건입니다.',
                      ),
                      const SizedBox(height: 8),
                      ...optionalDeferredEvents.map((state) {
                        final def = content.findEvent(state.eventId);
                        if (def == null) return const SizedBox.shrink();
                        final legacyName =
                            (def.legacyEndingKey != null && _account != null)
                            ? ReincarnationTips.findLegacyCharacterName(
                                _account!,
                                def.legacyEndingKey!,
                              )
                            : null;
                        return _EventCard(
                          character: character,
                          state: state,
                          event: def,
                          legacyName: legacyName,
                          isCarriedOver: true,
                          onTap: () => _openEvent(state, def),
                        );
                      }),
                      const SizedBox(height: 16),
                    ],
                    _SectionTitle(
                      title: '올해의 이벤트 목록 (${optionalYearEvents.length}건)',
                      subtitle: '필수 사건은 상단 [필수 사건] 메뉴에 표시되며, 주간 일정과 중복되지 않습니다.',
                    ),
                    const SizedBox(height: 8),
                    if (optionalYearEvents.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF171A27),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: const Text(
                          '현재 선택 가능한 추가 사건이 없습니다.',
                          style: TextStyle(color: Color(0xFFB9B2A5)),
                        ),
                      )
                    else
                      ...optionalYearEvents.map((state) {
                        final def = content.findEvent(state.eventId);
                        if (def == null) return const SizedBox.shrink();
                        final legacyName =
                            (def.legacyEndingKey != null && _account != null)
                            ? ReincarnationTips.findLegacyCharacterName(
                                _account!,
                                def.legacyEndingKey!,
                              )
                            : null;
                        return _EventCard(
                          character: character,
                          state: state,
                          event: def,
                          legacyName: legacyName,
                          isCarriedOver: false,
                          onTap: state.isPending
                              ? () => _openEvent(state, def)
                              : null,
                        );
                      }),
                    if (latestChronicle.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF141724),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Text(
                                  '최근 연대기',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFFB99B61),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Spacer(),
                                TextButton(
                                  onPressed: () =>
                                      context.push(AppRouter.chroniclePath),
                                  child: const Text('전체 보기'),
                                ),
                              ],
                            ),
                            Text(
                              latestChronicle,
                              style: const TextStyle(
                                color: Color(0xFFD4C9B5),
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(height: 1, color: Colors.white12),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: canStartWeek ? _startSelectedWeek : null,
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          _selectedActivities.isEmpty
                              ? '휴식하며 1주 보내기 (7일)'
                              : '이번 주 시작 (7일 진행)',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFB99B61),
                          foregroundColor: const Color(0xFF10121B),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: canAdvanceYear ? _handleNextYear : null,
                      child: Text('${character.age + 1}세'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimetableCard(Character character) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1D2234),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFB99B61)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${character.academyYear}학년 ${character.academyTerm.label} 시간표 편성 (${_draftTimetableIds.length}/${GameConfig.maxTimetableCourses})',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Color(0xFFE8DCC3),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '이번 학기 동안 들을 수업을 최대 3개까지 선택하세요.',
            style: TextStyle(fontSize: 12, color: Color(0xFFB9B2A5)),
          ),
          const SizedBox(height: 10),
          ...AcademyService.courses.map((course) {
            final selected = _draftTimetableIds.contains(course.id);
            final disabled =
                !selected &&
                _draftTimetableIds.length >= GameConfig.maxTimetableCourses;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: CheckboxListTile(
                dense: true,
                value: selected,
                onChanged: disabled
                    ? null
                    : (val) {
                        setState(() {
                          if (val == true) {
                            _draftTimetableIds.add(course.id);
                          } else {
                            _draftTimetableIds.remove(course.id);
                          }
                        });
                      },
                title: Text(
                  '${course.title} (${course.primaryStat.shortLabel})',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFE8DCC3),
                  ),
                ),
                subtitle: Text(
                  course.description,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFFB9B2A5),
                  ),
                ),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            );
          }),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: _draftTimetableIds.isEmpty ? null : _confirmTimetable,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB99B61),
                foregroundColor: const Color(0xFF10121B),
              ),
              child: const Text('시간표 확정'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreakChoiceCard(Character character) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1F2330),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF8CC59A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${character.academyYear}학년 ${character.academyTerm.label} 목표 선택',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Color(0xFFE8DCC3),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '방학 동안 집중할 과목(능력치) 1개나 소규모 도감 탐험을 고르세요.',
            style: TextStyle(fontSize: 12, color: Color(0xFFB9B2A5)),
          ),
          const SizedBox(height: 10),
          ...AcademyService.breakActivities.map((act) {
            final selected = _draftBreakActivityId == act.id;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: selected
                    ? const Color(0xFF233026)
                    : const Color(0xFF171A27),
                borderRadius: BorderRadius.circular(10),
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: selected
                        ? const Color(0xFF8CC59A)
                        : Colors.white38,
                  ),
                  title: Text(
                    act.title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFE8DCC3),
                    ),
                  ),
                  subtitle: Text(
                    act.description,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFFB9B2A5),
                    ),
                  ),
                  onTap: () => setState(() => _draftBreakActivityId = act.id),
                ),
              ),
            );
          }),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: _draftBreakActivityId == null
                  ? null
                  : _confirmBreakActivity,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF8CC59A),
                foregroundColor: const Color(0xFF10121B),
              ),
              child: const Text('방학 목표 확정'),
            ),
          ),
        ],
      ),
    );
  }
}

BuildContext dialogContextOrContext(BuildContext context) => context;

class _CharacterSummaryBanner extends StatelessWidget {
  const _CharacterSummaryBanner({
    required this.character,
    required this.raceName,
    required this.className,
    this.lastAgingSummary,
    this.promotionStatusText = '',
  });

  final Character character;
  final String raceName;
  final String className;
  final String? lastAgingSummary;
  final String promotionStatusText;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF171A27),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF6B5D41)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${character.name}  ·  ${character.age}세 ${character.formattedDate}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFE8DCC3),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF282218),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  character.academyPhase == AcademyPhase.enrolled
                      ? '${character.academyYear}학년 ${character.academyTerm.label}'
                      : '아카데미 졸업',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFFB99B61),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '$raceName · $className · 골드 ${character.gold} · 지위 ${character.socialStatus}',
            style: const TextStyle(fontSize: 12, color: Color(0xFFB9B2A5)),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                '열정 ${character.passion}/${GameConfig.maxPassion}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: character.passion <= 30
                      ? const Color(0xFFFF8787)
                      : character.passion >= 70
                      ? const Color(0xFF8CE99A)
                      : const Color(0xFFB99B61),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (character.passion / GameConfig.maxPassion).clamp(
                      0.0,
                      1.0,
                    ),
                    minHeight: 7,
                    backgroundColor: const Color(0xFF252638),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      character.passion <= 30
                          ? const Color(0xFFFF6B6B)
                          : character.passion >= 70
                          ? const Color(0xFF8CE99A)
                          : const Color(0xFFB99B61),
                    ),
                  ),
                ),
              ),
              if (character.passion <= 35) ...[
                const SizedBox(width: 8),
                const Text(
                  '20↓ 번아웃!',
                  style: TextStyle(
                    fontSize: 10,
                    color: Color(0xFFFF8787),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: StatType.values.map((stat) {
              final isMain = character.isMainStat(stat);
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isMain
                      ? const Color(0xFFB99B61).withValues(alpha: 0.22)
                      : const Color(0xFF252638),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: isMain
                        ? const Color(0xFFB99B61)
                        : Colors.transparent,
                  ),
                ),
                child: Text(
                  '${stat.shortLabel} ${character.stats.getDisplayValue(stat)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isMain ? FontWeight.bold : FontWeight.normal,
                    color: const Color(0xFFE8DCC3),
                  ),
                ),
              );
            }).toList(),
          ),
          if (lastAgingSummary != null) ...[
            const SizedBox(height: 8),
            Text(
              lastAgingSummary!,
              style: const TextStyle(fontSize: 11, color: Color(0xFFB99B61)),
            ),
          ],
          if (character.activeSpecialRouteId != null) ...[
            const SizedBox(height: 6),
            Text(
              '진행 중인 특수 루트: ${_routeLabel(character.activeSpecialRouteId!)}',
              style: const TextStyle(fontSize: 11, color: Color(0xFF8AA4D6)),
            ),
          ],
          if (promotionStatusText.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              promotionStatusText,
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF8CC59A),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _routeLabel(String routeId) {
    return switch (routeId) {
      'route_demon_lord' => '마왕의 귀환',
      'route_human_heir' => '잊힌 왕가의 후손',
      'route_elf_heir' => '세계수의 기억',
      'route_beast_chieftain' => '잊힌 발톱',
      'route_merchant' => '전설의 상인',
      'route_tower' => '마탑의 주인',
      'route_sword_saint' => '검성의 전설',
      'route_sanctuary' => '성역의 주인',
      'route_explorer' => '대륙 최고의 탐험가',
      'route_shadow_lord' => '그림자 군주',
      'route_noble_lord' => '영주의 탄생',
      'route_archmage' => '대마법사의 탄생',
      _ => routeId,
    };
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Color(0xFFE8DCC3),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 12, color: Color(0xFFB9B2A5)),
        ),
      ],
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.character,
    required this.state,
    required this.event,
    required this.isCarriedOver,
    this.legacyName,
    this.onTap,
  });

  final Character character;
  final CharacterEventState state;
  final EventDefinition event;
  final bool isCarriedOver;
  final String? legacyName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final deferredThisYear =
        state.status == EventStatus.deferrable &&
        state.deferCount > (character.age - state.appearedAtAge);

    final (statusLabel, statusColor) = switch (state.status) {
      EventStatus.requiredPending => ('필수 진행', const Color(0xFFD97757)),
      EventStatus.deferrable => (
        deferredThisYear ? '내년으로 보류됨' : '보류 가능',
        const Color(0xFFB99B61),
      ),
      EventStatus.completed => ('완료', const Color(0xFF6B9E78)),
      EventStatus.expired => ('만료', Colors.white38),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: state.isPending
            ? const Color(0xFF1A1E2E)
            : const Color(0xFF131520),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: state.status == EventStatus.requiredPending
                    ? const Color(0xFFD97757).withValues(alpha: 0.7)
                    : Colors.white12,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _TagChip(label: event.category.label),
                    _TagChip(label: statusLabel, color: statusColor),
                    if (isCarriedOver)
                      _TagChip(
                        label: '${state.appearedAtAge}세에서 이월',
                        color: const Color(0xFF8AA4D6),
                      ),
                    if (state.deadline != null && state.isPending)
                      _TagChip(
                        label: '${state.deadline}세 마감',
                        color: Colors.white54,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  event.title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: state.isPending
                        ? const Color(0xFFE8DCC3)
                        : Colors.white54,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  legacyName == null
                      ? event.description
                      : event.description.replaceAll(
                          '{legacy_name}',
                          legacyName!,
                        ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: state.isPending
                        ? const Color(0xFFB9B2A5)
                        : Colors.white38,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({required this.label, this.color = const Color(0xFFB9B2A5)});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _EventDetailSheet extends StatefulWidget {
  const _EventDetailSheet({
    required this.character,
    required this.eventState,
    required this.event,
    required this.content,
    required this.resolver,
    required this.battleResolver,
    required this.onResolveChoice,
    required this.onDefer,
    this.bonusMaxHp = 0,
    this.combatModifiers = const ShopCombatModifiers(),
    this.legacyName,
  });

  final Character character;
  final CharacterEventState eventState;
  final EventDefinition event;
  final GameContentBundle content;
  final EventResolver resolver;
  final BattleResolver battleResolver;
  final int bonusMaxHp;
  final ShopCombatModifiers combatModifiers;
  final String? legacyName;
  final Future<EventResolutionResult> Function(
    EventChoice choice, {
    BattleResult? battleResult,
  })
  onResolveChoice;
  final Future<void> Function() onDefer;

  @override
  State<_EventDetailSheet> createState() => _EventDetailSheetState();
}

class _EventDetailSheetState extends State<_EventDetailSheet> {
  EventChoice? _pendingBattleChoice;
  MonsterDefinition? _pendingMonster;
  BattleResult? _battleResult;
  EventResolutionResult? _result;
  bool _isPlayingBattle = false;
  bool _skipBattleAnimation = false;
  bool _isWorking = false;

  @override
  Widget build(BuildContext context) {
    final canDefer = widget.resolver.canDefer(widget.character, widget.event);

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: (_isPlayingBattle && _battleResult != null)
            ? BattleStageView(
                playerName: widget.character.name,
                classId: widget.character.classId,
                battleResult: _battleResult!,
                onFinish: () {
                  if (!mounted) return;
                  setState(() {
                    _isPlayingBattle = false;
                  });
                },
              )
            : _result != null
            ? _buildResultView(_result!)
            : (_pendingBattleChoice != null && _pendingMonster != null)
            ? _buildBattleStanceView(_pendingBattleChoice!, _pendingMonster!)
            : _buildChoiceView(canDefer),
      ),
    );
  }

  Widget _buildBattleStanceView(
    EventChoice choice,
    MonsterDefinition monster,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _TagChip(label: '자동 전투 준비', color: Color(0xFFD97757)),
        const SizedBox(height: 10),
        BattlePreviewArena(
          playerName: widget.character.name,
          classId: widget.character.classId,
          monsterId: monster.id,
          monsterName: monster.name,
        ),
        const SizedBox(height: 10),
        Text(
          monster.description,
          style: const TextStyle(color: Color(0xFFD4C9B5), height: 1.4),
        ),
        const SizedBox(height: 6),
        Text(
          () {
            final scaled = monster.scaledForAge(widget.character.age);
            final factor = MonsterDefinition.ageScaleFactor(
              widget.character.age,
            );
            return 'HP ${scaled.hp.round()} · 공격 ${scaled.attack.round()} · 방어 ${scaled.defense.round()} · 속도 ${scaled.speed.round()} '
                '(마왕 기운 ×${factor.toStringAsFixed(2)})';
          }(),
          style: const TextStyle(fontSize: 12, color: Color(0xFFB99B61)),
        ),
        if (widget.character.inventory.any(
          GameConfig.reviveItemHealRatios.containsKey,
        )) ...[
          const SizedBox(height: 6),
          Text(
            '자동 부활 소지: ${widget.character.inventory.where(GameConfig.reviveItemHealRatios.containsKey).map((id) => GameConfig.reviveItemLabels[id] ?? id).join(', ')}',
            style: const TextStyle(fontSize: 12, color: Color(0xFF8CC59A)),
          ),
        ],
        const SizedBox(height: 12),
        Material(
          color: const Color(0xFF1E2233),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: Colors.white12),
          ),
          child: CheckboxListTile(
            dense: true,
            value: _skipBattleAnimation,
            onChanged: (value) =>
                setState(() => _skipBattleAnimation = value ?? false),
            title: const Text(
              '전투 스킵 (바로 결과 보고 보기)',
              style: TextStyle(fontSize: 13, color: Color(0xFFE8DCC3)),
            ),
            controlAffinity: ListTileControlAffinity.leading,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          '전술을 선택하세요',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Color(0xFFE8DCC3),
          ),
        ),
        const SizedBox(height: 10),
        ...BattleStance.values.map(
          (stance) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: const Color(0xFF212538),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _isWorking
                    ? null
                    : () async {
                        setState(() => _isWorking = true);
                        final battle = widget.battleResolver.resolveBattle(
                          character: widget.character,
                          monster: monster,
                          stance: stance,
                          bonusMaxHp: widget.bonusMaxHp,
                          vitHpMultiplierBonus:
                              widget.combatModifiers.vitHpMultiplierBonus,
                          atkMultiplierBonus:
                              widget.combatModifiers.atkMultiplierBonus,
                          defVitMultiplierBonus:
                              widget.combatModifiers.defVitMultiplierBonus,
                          reviveHealRatioBonus:
                              widget.combatModifiers.reviveHealRatioBonus,
                        );
                        final result = await widget.onResolveChoice(
                          choice,
                          battleResult: battle,
                        );
                        if (!mounted) return;
                        setState(() {
                          _isWorking = false;
                          _battleResult = battle;
                          _result = result;
                          _isPlayingBattle = !_skipBattleAnimation;
                        });
                      },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF6B5D41)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stance.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFE8DCC3),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        stance.description,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFB9B2A5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _isWorking
                ? null
                : () => setState(() {
                    _pendingBattleChoice = null;
                    _pendingMonster = null;
                  }),
            child: const Text('돌아가기'),
          ),
        ),
      ],
    );
  }

  Widget _buildChoiceView(bool canDefer) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          children: [
            _TagChip(label: widget.event.category.label),
            if (widget.event.deferrable)
              _TagChip(
                label: widget.eventState.deadline != null
                    ? '보류 가능 (${widget.eventState.deadline}세 마감)'
                    : '보류 가능',
                color: const Color(0xFFB99B61),
              )
            else
              const _TagChip(label: '필수 진행', color: Color(0xFFD97757)),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          widget.event.title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFFE8DCC3),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          widget.legacyName == null
              ? widget.event.description
              : widget.event.description.replaceAll(
                  '{legacy_name}',
                  widget.legacyName!,
                ),
          style: const TextStyle(
            fontSize: 14,
            color: Color(0xFFD4C9B5),
            height: 1.5,
          ),
        ),
        const SizedBox(height: 18),
        ...widget.event.choices.map((choice) {
          final monster = choice.monsterId == null
              ? null
              : widget.content.findMonster(choice.monsterId!);
          final lacksGold =
              choice.minGold != null && widget.character.gold < choice.minGold!;
          String? chanceHint;
          Color hintColor = const Color(0xFFB99B61);
          if (lacksGold) {
            chanceHint =
                '골드 부족 (필요: ${choice.minGold}G · 보유: ${widget.character.gold}G)';
            hintColor = const Color(0xFFD97757);
          } else if (monster != null) {
            chanceHint = '자동 전투 · 상대: ${monster.name}';
          } else if (choice.check != null && choice.failureOutcome != null) {
            final pct =
                (widget.resolver.calculateSuccessChance(
                          widget.character,
                          choice.check!,
                        ) *
                        100)
                    .round();
            chanceHint = '${choice.check!.stat.shortLabel} 판정 · 예상 성공률 $pct%';
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: lacksGold
                  ? const Color(0xFF151722)
                  : const Color(0xFF212538),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: (_isWorking || lacksGold)
                    ? null
                    : () async {
                        if (monster != null) {
                          setState(() {
                            _pendingBattleChoice = choice;
                            _pendingMonster = monster;
                          });
                          return;
                        }
                        setState(() => _isWorking = true);
                        final result = await widget.onResolveChoice(choice);
                        if (!mounted) return;
                        setState(() {
                          _isWorking = false;
                          _result = result;
                        });
                      },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: lacksGold
                          ? Colors.white12
                          : const Color(0xFF6B5D41),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        choice.label,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: lacksGold
                              ? Colors.white38
                              : const Color(0xFFE8DCC3),
                        ),
                      ),
                      if (choice.description != null &&
                          choice.description!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          choice.description!,
                          style: TextStyle(
                            fontSize: 12,
                            color: lacksGold
                                ? Colors.white24
                                : const Color(0xFFB9B2A5),
                          ),
                        ),
                      ],
                      if (chanceHint != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          chanceHint,
                          style: TextStyle(
                            fontSize: 12,
                            color: hintColor,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        Row(
          children: [
            if (widget.event.deferrable)
              OutlinedButton(
                onPressed: (!canDefer || _isWorking)
                    ? null
                    : () async {
                        setState(() => _isWorking = true);
                        await widget.onDefer();
                        if (!mounted) return;
                        Navigator.of(context).pop();
                      },
                child: Text(canDefer ? '보류하기' : '추가 보류 불가'),
              ),
            const Spacer(),
            TextButton(
              onPressed: _isWorking ? null : () => Navigator.of(context).pop(),
              child: const Text('닫기'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildResultView(EventResolutionResult result) {
    final battle = _battleResult;
    final badgeText = battle != null
        ? '전투 ${battle.outcome.label}'
        : switch (result.checkPassed) {
            true => '판정 성공',
            false => '판정 실패',
            null => '결과 확정',
          };
    final badgeColor = battle != null
        ? switch (battle.outcome) {
            BattleOutcomeType.victory => const Color(0xFF6B9E78),
            BattleOutcomeType.defeat => const Color(0xFFD97757),
            BattleOutcomeType.escaped => const Color(0xFF8AA4D6),
          }
        : switch (result.checkPassed) {
            true => const Color(0xFF6B9E78),
            false => const Color(0xFFD97757),
            null => const Color(0xFFB99B61),
          };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TagChip(label: badgeText, color: badgeColor),
        const SizedBox(height: 10),
        Text(
          widget.event.title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFFE8DCC3),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          result.outcome.resultText,
          style: const TextStyle(
            fontSize: 14,
            color: Color(0xFFD4C9B5),
            height: 1.5,
          ),
        ),
        if (battle != null) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxHeight: 180),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF10121B),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white12),
            ),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: battle.logs.length,
              itemBuilder: (context, index) {
                final entry = battle.logs[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    entry.turn == 0
                        ? entry.message
                        : '[${entry.turn}턴] ${entry.message}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFD4C9B5),
                    ),
                  ),
                );
              },
            ),
          ),
          if (battle.consumedReviveItems.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: battle.consumedReviveItems
                  .map(
                    (id) => _TagChip(
                      label:
                          '자동 부활 아이템 사용: ${GameConfig.reviveItemLabels[id] ?? id}',
                      color: const Color(0xFF8CE99A),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (battle.goldReward > 0) ...[
            const SizedBox(height: 8),
            _TagChip(
              label: '전투 보상 골드 +${battle.goldReward}',
              color: const Color(0xFFB99B61),
            ),
          ],
        ],
        if (result.appliedEffectLabels.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: result.appliedEffectLabels
                .map(
                  (label) => _TagChip(
                    label: label,
                    color: const Color(0xFFB99B61),
                  ),
                )
                .toList(),
          ),
        ],
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB99B61),
              foregroundColor: const Color(0xFF10121B),
            ),
            child: Text(
              result.terminatesRun ? '결말 확인' : '확인',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }
}
