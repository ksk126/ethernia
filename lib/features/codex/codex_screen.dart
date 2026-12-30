import 'package:flutter/material.dart';

import '../../data/repositories/local/content_repository.dart';
import '../../data/repositories/local/local_save_repository.dart';
import '../../domain/config/game_config.dart';
import '../../domain/models/account_progress.dart';
import '../../domain/models/codex_definition.dart';
import '../../domain/services/codex_service.dart';

/// 계정 단위 도감 화면 (구상안 10장, 14.2).
class CodexScreen extends StatefulWidget {
  const CodexScreen({
    super.key,
    this.saveRepository,
    this.contentRepository,
  });

  final SaveRepository? saveRepository;
  final ContentRepository? contentRepository;

  @override
  State<CodexScreen> createState() => _CodexScreenState();
}

class _CodexScreenState extends State<CodexScreen> {
  late final SaveRepository _saveRepository;
  late final ContentRepository _contentRepository;

  AccountProgress? _account;
  List<CodexDefinition> _definitions = const [];
  CodexCategory? _selectedCategory;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _saveRepository = widget.saveRepository ?? LocalSaveRepository();
    _contentRepository = widget.contentRepository ?? ContentRepository();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        _saveRepository.loadAccountProgress(),
        _contentRepository.loadCodexDefinitions(),
      ]);
      if (!mounted) return;
      setState(() {
        _account = results[0] as AccountProgress;
        _definitions = results[1] as List<CodexDefinition>;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '도감 데이터를 불러오지 못했습니다: $error';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = _account;
    final filtered = _selectedCategory == null
        ? _definitions
        : _definitions
              .where((def) => def.category == _selectedCategory)
              .toList();
    final unlockedCount = account == null
        ? 0
        : _definitions
              .where((def) => account.codex.containsKey(def.entryId))
              .length;
    final completedCount = account == null
        ? 0
        : _definitions
              .where((def) {
                final e = account.codex[def.entryId];
                return e != null && e.discoveredLevel >= def.maxLevel;
              })
              .length;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _loading ? '도감' : '도감 ($unlockedCount / ${_definitions.length})',
        ),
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
        child: _error != null
            ? Center(
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              )
            : _loading || account == null
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1B1F30),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF6B5D41)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '세계의 진실 확장 단계: ${CodexService.currentTruthLevel(account)} / ${CodexService.truthMilestones.length}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFB99B61),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '완성(최종 단계): $completedCount / ${_definitions.length}  ·  보유 환생 재화: ${account.reincarnationCurrency}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF8CC59A),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              CodexService.nextTruthMilestoneHint(account),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFFD4C9B5),
                              ),
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: _definitions.isEmpty
                                    ? 0
                                    : (unlockedCount / _definitions.length)
                                          .clamp(0.0, 1.0),
                                minHeight: 5,
                                backgroundColor: const Color(0xFF252638),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  Color(0xFFB99B61),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: Row(
                          children: [
                            _CategoryChip(
                              label: '전체',
                              selected: _selectedCategory == null,
                              onTap: () =>
                                  setState(() => _selectedCategory = null),
                            ),
                            ...CodexCategory.values.map(
                              (category) => _CategoryChip(
                                label: category.label,
                                selected: _selectedCategory == category,
                                onTap: () => setState(
                                  () => _selectedCategory = category,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1, color: Colors.white12),
                      Expanded(
                        child: filtered.isEmpty
                            ? const Center(
                                child: Text(
                                  '표시할 도감 항목이 없습니다.',
                                  style: TextStyle(color: Color(0xFFB9B2A5)),
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: filtered.length,
                                separatorBuilder: (context, index) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final def = filtered[index];
                                  final entry = account.codex[def.entryId];
                                  final rewarded = account.rewardedCodexIds
                                      .contains(def.entryId);
                                  return _CodexEntryCard(
                                    definition: def,
                                    entry: entry,
                                    rewarded: rewarded,
                                  );
                                },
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

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: const Color(0xFFB99B61),
        labelStyle: TextStyle(
          color: selected ? const Color(0xFF10121B) : const Color(0xFFE8DCC3),
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        ),
        backgroundColor: const Color(0xFF1D2030),
        side: BorderSide.none,
      ),
    );
  }
}

class _CodexEntryCard extends StatelessWidget {
  const _CodexEntryCard({
    required this.definition,
    required this.entry,
    required this.rewarded,
  });

  final CodexDefinition definition;
  final CodexEntry? entry;
  final bool rewarded;

  @override
  Widget build(BuildContext context) {
    final isUnlocked = entry != null;
    final level = entry?.discoveredLevel ?? 0;
    final rewardAmount = GameConfig.codexCompletionReward(definition.maxLevel);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isUnlocked ? const Color(0xFF1A1E2E) : const Color(0xFF131520),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isUnlocked ? const Color(0xFF6B5D41) : Colors.white12,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF252638),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  definition.category.label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFFB99B61),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (isUnlocked)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6B9E78).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${CodexDefinition.stageLabel(level)} ($level/${definition.maxLevel})',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF8CC59A),
                    ),
                  ),
                )
              else
                const Text(
                  '미발견',
                  style: TextStyle(fontSize: 11, color: Colors.white38),
                ),
              const Spacer(),
              Text(
                rewarded
                    ? '보상 수령 (+$rewardAmount)'
                    : '완성 시 +$rewardAmount',
                style: TextStyle(
                  fontSize: 11,
                  color: rewarded
                      ? const Color(0xFF8CC59A)
                      : const Color(0xFFB99B61),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isUnlocked ? definition.title : '???',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isUnlocked ? const Color(0xFFE8DCC3) : Colors.white38,
            ),
          ),
          const SizedBox(height: 6),
          if (!isUnlocked)
            Text(
              definition.unlockHint,
              style: const TextStyle(fontSize: 12, color: Colors.white38),
            )
          else ...[
            for (var stage = 1; stage <= level; stage++)
              if (definition.stages.containsKey(stage))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '[${CodexDefinition.stageLabel(stage)}] ${definition.stages[stage]}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFD4C9B5),
                      height: 1.4,
                    ),
                  ),
                ),
            if (entry!.firstDiscoveredBy != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '최초 발견: ${entry!.firstDiscoveredBy}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFFB99B61),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
