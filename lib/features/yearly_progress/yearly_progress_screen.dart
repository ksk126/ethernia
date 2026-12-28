import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../data/repositories/local/content_repository.dart';
import '../../data/repositories/local/local_save_repository.dart';
import '../../domain/models/account_progress.dart';
import '../../domain/models/character.dart';
import '../../domain/models/event_definition.dart';
import '../../domain/models/stats.dart';
import '../../domain/services/event_resolver.dart';
import '../../domain/services/yearly_progression_service.dart';

/// 연간 진행 및 이벤트 처리 화면 (구상안 6장, 14.2, #36~#38).
class YearlyProgressScreen extends StatefulWidget {
  const YearlyProgressScreen({
    super.key,
    this.saveRepository,
    this.contentRepository,
    this.eventResolver,
    this.progressionService,
  });

  final SaveRepository? saveRepository;
  final ContentRepository? contentRepository;
  final EventResolver? eventResolver;
  final YearlyProgressionService? progressionService;

  @override
  State<YearlyProgressScreen> createState() => _YearlyProgressScreenState();
}

class _YearlyProgressScreenState extends State<YearlyProgressScreen> {
  late final SaveRepository _saveRepository;
  late final ContentRepository _contentRepository;
  late final EventResolver _eventResolver;
  late final YearlyProgressionService _progressionService;

  Character? _character;
  GameContentBundle? _content;
  String? _error;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _saveRepository = widget.saveRepository ?? LocalSaveRepository();
    _contentRepository = widget.contentRepository ?? ContentRepository();
    _eventResolver = widget.eventResolver ?? EventResolver();
    _progressionService =
        widget.progressionService ?? YearlyProgressionService();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        _saveRepository.loadCurrentCharacter(),
        _contentRepository.loadInitialContent(),
      ]);
      final character = results[0] as Character?;
      final content = results[1] as GameContentBundle;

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
    if (character == null || _isBusy) return;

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
        resolver: _eventResolver,
        onSelectChoice: (choice) async {
          final result = _eventResolver.resolveChoice(
            character: character,
            event: definition,
            choice: choice,
          );
          await _persistAfterEvent(result);
          if (mounted) {
            setState(() {
              _character = result.character;
            });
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
  }

  Future<void> _persistAfterEvent(EventResolutionResult result) async {
    await _saveRepository.saveCurrentCharacter(result.character);
    if (result.codexUnlocks.isEmpty) return;

    final account = await _saveRepository.loadAccountProgress();
    final updatedCodex = Map<String, CodexEntry>.from(account.codex);
    final updatedFlags = Set<String>.from(account.unlockedStoryFlags);

    for (final notice in result.codexUnlocks) {
      if (!updatedCodex.containsKey(notice.entryId)) {
        updatedCodex[notice.entryId] = CodexEntry(
          entryId: notice.entryId,
          category: CodexCategory.fromId(notice.categoryId),
          discoveredLevel: 1,
          firstDiscoveredBy: result.character.name,
          discoveryHistory: ['${result.character.age}세 사건 중 발견'],
        );
      }
      updatedFlags.add('codex_${notice.entryId}');
    }

    await _saveRepository.saveAccountProgress(
      account.copyWith(codex: updatedCodex, unlockedStoryFlags: updatedFlags),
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
      final result = _progressionService.advanceYear(
        character: character,
        eventPool: content.events,
      );
      await _saveRepository.saveCurrentCharacter(result.character);

      if (!mounted) return;
      setState(() {
        _character = result.character;
        _isBusy = false;
      });

      final messages = <String>[];
      if (result.graduatedThisYear) {
        messages.add('왕립 아카데미를 졸업했습니다!');
      }
      if (result.expiredEventIds.isNotEmpty) {
        messages.add('기한 만료된 사건 ${result.expiredEventIds.length}건이 정리되었습니다.');
      }
      messages.add(
        '${result.character.age}세가 되었습니다. 신규 사건 ${result.newEvents.length}건 발생.',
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
      builder: (context) => AlertDialog(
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
                Text('소지품: ${character.inventory.join(', ')}'),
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
                        '${character.stats.getDisplayValue(stat)}',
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
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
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
                        return _EventCard(
                          character: character,
                          state: state,
                          event: def,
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
                        return _EventCard(
                          character: character,
                          state: state,
                          event: def,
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
  });

  final Character character;
  final String raceName;
  final String className;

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
        ],
      ),
    );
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
    this.onTap,
  });

  final Character character;
  final CharacterEventState state;
  final EventDefinition event;
  final bool isCarriedOver;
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
                  event.description,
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
    required this.resolver,
    required this.onSelectChoice,
    required this.onDefer,
  });

  final Character character;
  final CharacterEventState eventState;
  final EventDefinition event;
  final EventResolver resolver;
  final Future<EventResolutionResult> Function(EventChoice choice)
  onSelectChoice;
  final Future<void> Function() onDefer;

  @override
  State<_EventDetailSheet> createState() => _EventDetailSheetState();
}

class _EventDetailSheetState extends State<_EventDetailSheet> {
  EventResolutionResult? _result;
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
        child: _result != null
            ? _buildResultView(_result!)
            : _buildChoiceView(canDefer),
      ),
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
          widget.event.description,
          style: const TextStyle(
            fontSize: 14,
            color: Color(0xFFD4C9B5),
            height: 1.5,
          ),
        ),
        const SizedBox(height: 18),
        ...widget.event.choices.map((choice) {
          String? chanceHint;
          if (choice.check != null && choice.failureOutcome != null) {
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
              color: const Color(0xFF212538),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _isWorking
                    ? null
                    : () async {
                        setState(() => _isWorking = true);
                        final result = await widget.onSelectChoice(choice);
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
                    border: Border.all(color: const Color(0xFF6B5D41)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        choice.label,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFE8DCC3),
                        ),
                      ),
                      if (choice.description != null &&
                          choice.description!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          choice.description!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFB9B2A5),
                          ),
                        ),
                      ],
                      if (chanceHint != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          chanceHint,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFB99B61),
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
    final badgeText = switch (result.checkPassed) {
      true => '판정 성공',
      false => '판정 실패',
      null => '결과 확정',
    };
    final badgeColor = switch (result.checkPassed) {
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
        if (result.appliedEffectLabels.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: result.appliedEffectLabels
                .map((label) => _TagChip(label: label, color: const Color(0xFFB99B61)))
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
            child: const Text('확인', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }
}
