import 'package:flutter/material.dart';

import '../../data/repositories/local/content_repository.dart';
import '../../data/repositories/local/local_save_repository.dart';
import '../../domain/models/account_progress.dart';
import '../../domain/models/character.dart';
import '../../domain/models/stats.dart';

/// 엔딩 달성 캐릭터 보관함 화면 (구상안 11.1~11.2, 14.2).
class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({
    super.key,
    this.saveRepository,
    this.contentRepository,
  });

  final SaveRepository? saveRepository;
  final ContentRepository? contentRepository;

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  late final SaveRepository _saveRepository;
  late final ContentRepository _contentRepository;

  AccountProgress? _account;
  GameContentBundle? _content;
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
        _contentRepository.loadInitialContent(),
      ]);
      if (!mounted) return;
      setState(() {
        _account = results[0] as AccountProgress;
        _content = results[1] as GameContentBundle;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '보관함을 불러오지 못했습니다: $error';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = _account;
    final content = _content;
    final archived = account == null
        ? const <Character>[]
        : account.archive.reversed.toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _loading ? '보관함' : '보관함 (${archived.length}명)',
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
            : _loading || content == null
            ? const Center(child: CircularProgressIndicator())
            : archived.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    '아직 보관함에 등록된 캐릭터가 없습니다.\n'
                    '엔딩을 달성한 캐릭터만 이곳에 영구 기록됩니다.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFFB9B2A5), height: 1.5),
                  ),
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: archived.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final character = archived[index];
                      final raceName =
                          content.findRace(character.raceId)?.name ??
                          character.raceId;
                      final className =
                          content.findClass(character.classId)?.name ??
                          character.classId;
                      final endingTitle = character.endingId == null
                          ? '엔딩 달성'
                          : (content.findEnding(character.endingId!)?.title ??
                                character.endingId!);
                      final traitNames = character.traitIds
                          .map((id) => content.findTrait(id)?.name ?? id)
                          .join(', ');
                      final summary = character.chronicle.isNotEmpty
                          ? character.chronicle.last.narrativeText
                          : '';

                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A1E2E),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF8C7242)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${character.name} · ${character.age}세',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFFE8DCC3),
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFB99B61)
                                        .withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    endingTitle,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFFE8DCC3),
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$raceName · $className · 특성: $traitNames',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFFB9B2A5),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: StatType.values.map((stat) {
                                final isMain = character.isMainStat(stat);
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isMain
                                        ? const Color(0xFFB99B61)
                                              .withValues(alpha: 0.22)
                                        : const Color(0xFF252638),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '${stat.shortLabel} ${character.stats.getDisplayValue(stat)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFFE8DCC3),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            if (summary.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                summary,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFFD4C9B5),
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
      ),
    );
  }
}
