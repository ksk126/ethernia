import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../data/repositories/local/content_repository.dart';
import '../../data/repositories/local/local_save_repository.dart';
import '../../domain/models/character.dart';
import '../../domain/models/stats.dart';

class TitleScreen extends StatefulWidget {
  const TitleScreen({
    super.key,
    this.saveRepository,
    this.contentRepository,
  });

  final SaveRepository? saveRepository;
  final ContentRepository? contentRepository;

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> {
  late final SaveRepository _saveRepository;
  late final ContentRepository _contentRepository;

  Character? _savedCharacter;
  bool _isLoadingSave = true;

  @override
  void initState() {
    super.initState();
    _saveRepository = widget.saveRepository ?? LocalSaveRepository();
    _contentRepository = widget.contentRepository ?? ContentRepository();
    _loadSavedCharacter();
  }

  Future<void> _loadSavedCharacter() async {
    final character = await _saveRepository.loadCurrentCharacter();
    if (!mounted) return;
    setState(() {
      _savedCharacter = character;
      _isLoadingSave = false;
    });
  }

  Future<void> _handleStartNewLife() async {
    if (_savedCharacter != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF191C2B),
          title: const Text('새 인생을 시작할까요?'),
          content: Text(
            '진행 중인 캐릭터 "${_savedCharacter!.name}"의 저장 데이터가 새 캐릭터로 교체됩니다.\n'
            '계정 도감과 메타 진행 기록은 유지됩니다.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('취소'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('새로 시작'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    await context.push(AppRouter.characterCreationPath);
    if (mounted) {
      await _loadSavedCharacter();
    }
  }

  Future<void> _handleContinue() async {
    final character = _savedCharacter;
    if (character == null) return;

    GameContentBundle? bundle;
    try {
      bundle = await _contentRepository.loadInitialContent();
    } catch (_) {
      bundle = null;
    }
    if (!mounted) return;

    final raceName = bundle?.findRace(character.raceId)?.name ?? character.raceId;
    final className =
        bundle?.findClass(character.classId)?.name ?? character.classId;
    final traitNames = character.traitIds
        .map((id) => bundle?.findTrait(id)?.name ?? id)
        .join(', ');
    final mainStatLabels = character.mainStats
        .map((stat) => '${stat.label}(${stat.shortLabel})')
        .join(', ');
    final latestChronicle =
        character.chronicle.isNotEmpty ? character.chronicle.last.narrativeText : '';

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF191C2B),
        title: Text('${character.name} · ${character.age}세'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$raceName · $className · 아카데미 ${character.academyPhase.label}',
                style: const TextStyle(color: Color(0xFFE8DCC3)),
              ),
              const SizedBox(height: 12),
              Text(
                '주력 능력치(고정): $mainStatLabels',
                style: const TextStyle(color: Color(0xFFB99B61)),
              ),
              const SizedBox(height: 4),
              Text('특성: $traitNames'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: StatType.values.map((type) {
                  final isMain = character.isMainStat(type);
                  return Chip(
                    label: Text(
                      '${type.shortLabel} ${character.stats.getDisplayValue(type)}',
                      style: TextStyle(
                        color: isMain
                            ? const Color(0xFF10121B)
                            : const Color(0xFFE8DCC3),
                        fontWeight: isMain ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    backgroundColor: isMain
                        ? const Color(0xFFB99B61)
                        : const Color(0xFF252638),
                    side: BorderSide.none,
                  );
                }).toList(),
              ),
              if (latestChronicle.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  latestChronicle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFFB9B2A5),
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                '아카데미·연간 이벤트 진행 화면은 다음 단계(2주차)에서 연결됩니다.',
                style: TextStyle(fontSize: 12, color: Colors.white54),
              ),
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
    final canContinue = !_isLoadingSave && _savedCharacter != null;

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF252638),
              Color(0xFF10121B),
              Color(0xFF090A10),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Spacer(flex: 2),
                    const Text(
                      'ETHERNIA',
                      style: TextStyle(
                        fontSize: 42,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 8,
                        color: Color(0xFFE8DCC3),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'CHRONICLES',
                      style: TextStyle(
                        fontSize: 18,
                        letterSpacing: 6,
                        color: Color(0xFFB99B61),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      '영원의 세계에서, 새로운 이야기가 시작된다.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFFB9B2A5),
                      ),
                    ),
                    const Spacer(flex: 2),
                    _MenuButton(
                      label: '새 인생 시작',
                      isPrimary: true,
                      onPressed: _handleStartNewLife,
                    ),
                    const SizedBox(height: 10),
                    _MenuButton(
                      label: canContinue
                          ? '이어하기 (${_savedCharacter!.name})'
                          : '이어하기',
                      onPressed: canContinue ? _handleContinue : null,
                    ),
                    const SizedBox(height: 10),
                    const _MenuButton(label: '보관함 (준비 중)'),
                    const SizedBox(height: 10),
                    const _MenuButton(label: '도감 (준비 중)'),
                    const SizedBox(height: 10),
                    const _MenuButton(label: '설정 (준비 중)'),
                    const Spacer(),
                    const Text(
                      'ETHERNIA CHRONICLES',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.white38,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    required this.label,
    this.onPressed,
    this.isPrimary = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    if (isPrimary) {
      return SizedBox(
        width: double.infinity,
        height: 50,
        child: FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFB99B61),
            foregroundColor: const Color(0xFF10121B),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          child: Text(label),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 44,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFE8DCC3),
          disabledForegroundColor: Colors.white30,
          side: BorderSide(
            color: onPressed != null
                ? const Color(0xFF6B5D41)
                : Colors.white12,
          ),
        ),
        child: Text(label),
      ),
    );
  }
}
