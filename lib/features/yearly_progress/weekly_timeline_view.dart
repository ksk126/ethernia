import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/services/academy_story_service.dart';
import '../../domain/services/weekly_simulation_service.dart';

/// 주간(7일) 진행을 전투씬처럼 하루씩 재생하고, 돌발 선택지가 뜨면 일시 정지해 입력을 받는 위젯.
class WeeklyTimelineView extends StatefulWidget {
  const WeeklyTimelineView({
    super.key,
    required this.characterName,
    required this.plan,
    required this.onFinish,
    this.dayDuration = const Duration(milliseconds: 520),
  });

  final String characterName;
  final WeeklySimulationPlan plan;
  final void Function(List<MicroEventChoice> pickedMicroChoices) onFinish;
  final Duration dayDuration;

  @override
  State<WeeklyTimelineView> createState() => _WeeklyTimelineViewState();
}

class _WeeklyTimelineViewState extends State<WeeklyTimelineView> {
  Timer? _timer;
  int _visibleIndex = 0;
  bool _finished = false;
  MicroEvent? _pausedMicroEvent;
  final Set<String> _resolvedMicroIds = {};
  final List<MicroEventChoice> _pickedMicroChoices = [];
  final List<String> _extraLogs = [];

  @override
  void initState() {
    super.initState();
    _checkCurrentDayMicroOrSchedule();
  }

  void _checkCurrentDayMicroOrSchedule() {
    _timer?.cancel();
    final steps = widget.plan.steps;
    if (steps.isEmpty) {
      setState(() => _finished = true);
      return;
    }

    final current = steps[_visibleIndex.clamp(0, steps.length - 1)];
    if (current.microEvent != null &&
        !_resolvedMicroIds.contains(current.microEvent!.id)) {
      setState(() {
        _pausedMicroEvent = current.microEvent;
      });
      return;
    }

    if (_visibleIndex >= steps.length - 1) {
      setState(() => _finished = true);
      return;
    }

    _timer = Timer(widget.dayDuration, () {
      if (!mounted) return;
      setState(() {
        _visibleIndex++;
      });
      _checkCurrentDayMicroOrSchedule();
    });
  }

  void _pickMicroChoice(MicroEventChoice choice) {
    final micro = _pausedMicroEvent;
    if (micro == null) return;
    final resolved = WeeklySimulationService().resolveMicroChoice(choice);
    setState(() {
      _resolvedMicroIds.add(micro.id);
      _pickedMicroChoices.add(resolved);
      _extraLogs.add('↳ [${micro.title}] ${resolved.resultText}');
      _pausedMicroEvent = null;
    });
    _checkCurrentDayMicroOrSchedule();
  }

  void _skipRemaining() {
    _timer?.cancel();
    final steps = widget.plan.steps;
    for (var i = _visibleIndex; i < steps.length; i++) {
      final micro = steps[i].microEvent;
      if (micro != null && !_resolvedMicroIds.contains(micro.id)) {
        setState(() {
          _visibleIndex = i;
          _pausedMicroEvent = micro;
        });
        return;
      }
    }
    setState(() {
      _visibleIndex = (steps.length - 1).clamp(0, steps.length);
      _finished = true;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final steps = widget.plan.steps;
    final first = steps.first;
    final last = steps.last;
    final current = steps[_visibleIndex.clamp(0, steps.length - 1)];
    final progress = steps.isEmpty
        ? 1.0
        : ((_visibleIndex + 1) / steps.length).clamp(0.0, 1.0);

    final shownLines = <String>[];
    for (var i = 0; i <= _visibleIndex && i < steps.length; i++) {
      shownLines.add(steps[i].message);
    }
    shownLines.addAll(_extraLogs);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF171A27),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF8C7242)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFB99B61).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _finished
                      ? '주간 일정 완료'
                      : _pausedMicroEvent != null
                      ? '돌발 상황 발생'
                      : '일정 진행 중',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFB99B61),
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '${first.month}월 ${first.day}일 ~ ${last.month}월 ${last.day}일',
                style: const TextStyle(fontSize: 12, color: Color(0xFFD4C9B5)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: const Color(0xFF252638),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFFB99B61),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF111420),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${current.month}월 ${current.day}일 · ${current.activityTitle}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFE8DCC3),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  current.message,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFFD4C9B5),
                    height: 1.4,
                  ),
                ),
                if (current.statDeltas.isNotEmpty ||
                    current.goldDelta != 0 ||
                    current.passionDelta != 0 ||
                    current.socialDelta != 0 ||
                    current.relationshipDeltas.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      ...current.statDeltas.entries.map(
                        (e) => _MiniBadge(
                          label:
                              '${e.key.shortLabel} ${e.value >= 0 ? '+' : ''}${e.value.toStringAsFixed(1)}',
                          color: e.value >= 0
                              ? const Color(0xFF8CC59A)
                              : const Color(0xFFD97757),
                        ),
                      ),
                      ...current.relationshipDeltas.entries.map(
                        (e) => _MiniBadge(
                          label:
                              '${AcademyStageCondition.npcLabel(e.key)} ${e.value >= 0 ? '+' : ''}${e.value}',
                          color: e.value >= 0
                              ? const Color(0xFFF2A7C6)
                              : const Color(0xFFD97757),
                        ),
                      ),
                      if (current.socialDelta != 0)
                        _MiniBadge(
                          label:
                              '지위 ${current.socialDelta >= 0 ? '+' : ''}${current.socialDelta}',
                          color: const Color(0xFF8AA4D6),
                        ),
                      if (current.passionDelta != 0)
                        _MiniBadge(
                          label:
                              '열정 ${current.passionDelta >= 0 ? '+' : ''}${current.passionDelta}',
                          color: current.passionDelta >= 0
                              ? const Color(0xFF7FD9FF)
                              : const Color(0xFFD97757),
                        ),
                      if (current.goldDelta != 0)
                        _MiniBadge(
                          label:
                              '골드 ${current.goldDelta >= 0 ? '+' : ''}${current.goldDelta}G',
                          color: const Color(0xFFB99B61),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (_pausedMicroEvent != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF242031),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD97757)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '돌발 이벤트 · ${_pausedMicroEvent!.title}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFE8DCC3),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _pausedMicroEvent!.prompt,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFD4C9B5),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ..._pausedMicroEvent!.choices.map(
                    (choice) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () => _pickMicroChoice(choice),
                          style: OutlinedButton.styleFrom(
                            alignment: Alignment.centerLeft,
                            side: const BorderSide(color: Color(0xFFB99B61)),
                            foregroundColor: const Color(0xFFE8DCC3),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          child: Text(choice.label),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            height: 130,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF0E1019),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white12),
            ),
            child: ListView.builder(
              itemCount: shownLines.length,
              itemBuilder: (context, index) {
                final line = shownLines[shownLines.length - 1 - index];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    line,
                    style: TextStyle(
                      fontSize: 12,
                      color: index == 0
                          ? const Color(0xFFE8DCC3)
                          : Colors.white54,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (!_finished)
                OutlinedButton.icon(
                  onPressed: _skipRemaining,
                  icon: const Icon(Icons.skip_next_rounded, size: 18),
                  label: const Text('주간 스킵'),
                ),
              const Spacer(),
              FilledButton(
                onPressed: _finished
                    ? () => widget.onFinish(_pickedMicroChoices)
                    : null,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFB99B61),
                  foregroundColor: const Color(0xFF10121B),
                ),
                child: const Text(
                  '주간 결과 확인',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
