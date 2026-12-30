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
import '../../domain/services/battle_resolver.dart';
import '../../domain/services/codex_service.dart';
import '../../domain/services/event_resolver.dart';
import '../../domain/services/reincarnation_service.dart';
import '../../domain/services/reincarnation_shop_service.dart';
import '../../domain/services/reincarnation_tips.dart';
import '../../domain/services/run_ending_service.dart';
import '../../domain/services/yearly_progression_service.dart';
import '../battle/battle_stage_view.dart';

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

  late final SaveRepository _saveRepository;
  late final ContentRepository _contentRepository;
  late final EventResolver _eventResolver;
  late final BattleResolver _battleResolver;
  late final YearlyProgressionService _progressionService;

  Character? _character;
  AccountProgress? _account;
  GameContentBundle? _content;
  String? _error;
  bool _isBusy = false;
  String? _lastAgingSummary;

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

    final updatedCharacter = earnedCodexCurrency == 0
        ? result.character
        : result.character.copyWith(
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
    final className =
        content.findClass(character.classId)?.name ?? character.classId;
    final traitNames = character.traitIds
        .map((id) => content.findTrait(id)?.name ?? id)
        .join(', ');

    showDialog<void>(
      context: context,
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
              Text('골드: ${character.gold} · 사회적 지위: ${character.socialStatus}'),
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
        title: Text(character == null ? '연간 진행' : '${character.age}세 · 연간 진행'),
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
    final className =
        content.findClass(character.classId)?.name ?? character.classId;
    final deferredEvents = character.deferredEvents;
    final currentYearEvents = character.currentYearEvents;
    final canAdvance = !character.hasUnresolvedRequiredEvents && !_isBusy;
    final latestChronicle = character.chronicle.isNotEmpty
        ? character.chronicle.last.narrativeText
        : '';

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
                    ),
                    const SizedBox(height: 16),
                    if (deferredEvents.isNotEmpty) ...[
                      const _SectionTitle(
                        title: '이월 이벤트',
                        subtitle: '이전 해에서 보류되어 넘어온 사건입니다.',
                      ),
                      const SizedBox(height: 8),
                      ...deferredEvents.map((state) {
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
                      title: '올해의 이벤트 (${currentYearEvents.length}건)',
                      subtitle: character.hasUnresolvedRequiredEvents
                          ? '필수 사건을 모두 완료해야 다음 해로 넘어갈 수 있습니다.'
                          : '다음 해로 진행할 준비가 되었습니다.',
                    ),
                    const SizedBox(height: 8),
                    if (currentYearEvents.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF171A27),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: const Text(
                          '올해 조건에 맞는 신규 사건이 더 이상 없습니다. 다음 해로 진행해 보세요.',
                          style: TextStyle(color: Color(0xFFB9B2A5)),
                        ),
                      )
                    else
                      ...currentYearEvents.map((state) {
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
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: canAdvance ? _handleNextYear : null,
                  icon: const Icon(Icons.fast_forward_rounded),
                  label: Text(
                    character.hasUnresolvedRequiredEvents
                        ? '필수 사건 완료 필요'
                        : '다음 해 (${character.age + 1}세)',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFB99B61),
                    foregroundColor: const Color(0xFF10121B),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CharacterSummaryBanner extends StatelessWidget {
  const _CharacterSummaryBanner({
    required this.character,
    required this.raceName,
    required this.className,
    this.lastAgingSummary,
  });

  final Character character;
  final String raceName;
  final String className;
  final String? lastAgingSummary;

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
                  '${character.name}  ·  ${character.age}세',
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
                      ? '아카데미 재학 중'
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
          'HP ${monster.hp.round()} · 공격 ${monster.attack.round()} · 방어 ${monster.defense.round()} · 속도 ${monster.speed.round()}',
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
