import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../data/repositories/local/content_repository.dart';
import '../../data/repositories/local/local_save_repository.dart';
import '../../domain/config/game_config.dart';
import '../../domain/models/account_progress.dart';
import '../../domain/models/character.dart';
import '../../domain/models/event_definition.dart';
import '../../domain/services/codex_service.dart';
import '../../domain/services/event_resolver.dart';
import '../../domain/services/yearly_progression_service.dart';

/// 왕립 아카데미 입학 프롤로그 화면 (구상안 5장, #35).
///
/// 2단계 튜토리얼(1단계: 교정 견학 선택 → 2단계: 입학 시험 응시)을 마친 뒤
/// 본편 주간 진행으로 진입한다. (필요 시 스킵 가능)
class AcademyPrologueScreen extends StatefulWidget {
  const AcademyPrologueScreen({
    super.key,
    this.saveRepository,
    this.contentRepository,
    this.progressionService,
  });

  final SaveRepository? saveRepository;
  final ContentRepository? contentRepository;
  final YearlyProgressionService? progressionService;

  @override
  State<AcademyPrologueScreen> createState() => _AcademyPrologueScreenState();
}

class _AcademyPrologueScreenState extends State<AcademyPrologueScreen> {
  static const List<_OrientationOption> _options = [
    _OrientationOption(
      id: 'training_yard',
      title: '연무장 둘러보기',
      description: '검을 맞대는 생도들의 기합이 울려 퍼진다. 전선과 규율을 먼저 익힌다.',
      flag: 'academy_tour_yard',
      chronicleText: '입학 첫날 연무장을 둘러보며 기합과 규율을 몸으로 느꼈다.',
    ),
    _OrientationOption(
      id: 'library',
      title: '대도서관 둘러보기',
      description: '천장까지 닿는 서가 사이로 고대의 마도서와 왕국 연대기가 놓여 있다.',
      flag: 'academy_tour_library',
      chronicleText: '입학 첫날 대도서관을 거닐며 방대한 기록에 매료되었다.',
    ),
    _OrientationOption(
      id: 'workshop',
      title: '공학 공방 둘러보기',
      description: '태엽과 증기, 마도 회로가 맞물려 돌아가는 소리가 호기심을 자극한다.',
      flag: 'academy_tour_workshop',
      chronicleText: '입학 첫날 공방의 정교한 장치들을 살피며 영감을 얻었다.',
    ),
    _OrientationOption(
      id: 'chapel',
      title: '예배당 들르기',
      description: '고요한 종소리 아래에서 마음을 가다듬고 다가올 세월을 기도한다.',
      flag: 'academy_tour_chapel',
      chronicleText: '입학 첫날 조용한 예배당에서 앞으로의 여정을 다짐했다.',
    ),
  ];

  late final SaveRepository _saveRepository;
  late final ContentRepository _contentRepository;
  late final YearlyProgressionService _progressionService;

  static const CodexService _codexService = CodexService();

  Character? _character;
  GameContentBundle? _content;
  String? _error;
  String? _selectedOptionId;
  String? _selectedExamChoiceId;
  int _step = 0; // 0: 교정 견학, 1: 입학 시험 튜토리얼
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _saveRepository = widget.saveRepository ?? LocalSaveRepository();
    _contentRepository = widget.contentRepository ?? ContentRepository();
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
      if (character.isAcademyPrologueFinished) {
        context.go(AppRouter.yearlyProgressPath);
        return;
      }
      setState(() {
        _character = character;
        _content = content;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '아카데미 정보를 불러오지 못했습니다: $error';
      });
    }
  }

  Future<void> _finishPrologue({required bool skipped}) async {
    final character = _character;
    final content = _content;
    if (character == null || content == null || _isSubmitting) return;

    _OrientationOption? chosen;
    if (!skipped && _selectedOptionId != null) {
      chosen = _options.firstWhere((o) => o.id == _selectedOptionId);
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      var account = await _saveRepository.loadAccountProgress();
      final examCodexUnlocks = <CodexUnlockNotice>[];
      final updated = _progressionService.completeAcademyPrologue(
        character: character,
        eventPool: content.events,
        skipped: skipped,
        orientationChronicleText: chosen?.chronicleText,
        bonusFlag: chosen?.flag,
        entranceExamChoiceId: skipped ? null : _selectedExamChoiceId,
        outExamCodexUnlocks: examCodexUnlocks,
        accountFlags: account.unlockedStoryFlags,
        codexCount: account.codex.length,
        totalRuns: account.totalRuns,
      );

      var finalCharacter = updated;
      if (examCodexUnlocks.isNotEmpty) {
        var codexEarned = 0;
        for (final notice in examCodexUnlocks) {
          final def = content.findCodexDefinition(notice.entryId);
          final outcome = _codexService.unlockOrAdvanceWithReward(
            account: account,
            entryId: notice.entryId,
            category: CodexCategory.fromId(notice.categoryId),
            discoverer: finalCharacter,
            historyNote: '${finalCharacter.age}세 입학 시험',
            advanceIfUnlocked: true,
            definition: def,
          );
          account = outcome.account;
          codexEarned += outcome.currencyEarned;
        }
        if (codexEarned > 0) {
          finalCharacter = finalCharacter.copyWith(
            codexCurrencyEarned:
                finalCharacter.codexCurrencyEarned + codexEarned,
          );
        }
      }

      await _saveRepository.saveCurrentCharacter(finalCharacter);

      if (skipped) {
        account = account.copyWith(
          settings: account.settings.copyWith(skipAcademyTutorial: true),
        );
      }
      await _saveRepository.saveAccountProgress(account);

      if (!mounted) return;
      context.go(AppRouter.yearlyProgressPath);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('진행 중 오류가 발생했습니다: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('왕립 아카데미 입학'),
        automaticallyImplyLeading: false,
        actions: [
          if (_character != null && _content != null)
            TextButton(
              onPressed: _isSubmitting
                  ? null
                  : () => _finishPrologue(skipped: true),
              child: const Text(
                '스킵',
                style: TextStyle(color: Color(0xFFB99B61)),
              ),
            ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF1F2235),
              Color(0xFF10121B),
              Color(0xFF0A0C12),
            ],
          ),
        ),
        child: SafeArea(child: _buildBody()),
      ),
    );
  }

  Widget _buildBody() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.redAccent),
          ),
        ),
      );
    }

    final character = _character;
    final content = _content;
    if (character == null || content == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final raceName = content.findRace(character.raceId)?.name ?? character.raceId;
    final className =
        content.findClass(character.classId)?.name ?? character.classId;
    EventDefinition? examEvent;
    for (final e in content.events) {
      if (e.eventId == 'EVT_ACADEMY_ENTRANCE_EXAM_059') {
        examEvent = e;
        break;
      }
    }
    final isExamStep = _step == 1 && examEvent != null;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF171A27),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF6B5D41)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${character.age}세 · $raceName $className ${character.name} · 튜토리얼 ${isExamStep ? '2/2' : '1/2'}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFFB99B61),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isExamStep
                                ? examEvent.title
                                : '왕립 종합 아카데미에 오신 것을 환영합니다',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFE8DCC3),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isExamStep
                                ? '${examEvent.description}\n※ 입학 시험을 마치면 본격적인 학기·주간 생활이 시작됩니다.'
                                : '왕립 아카데미는 1학기(3~6월)·여름방학(7~8월)·2학기(9~12월)·겨울방학(1~2월)으로 흐릅니다. '
                                      '매월 30일을 기준으로 매주 최대 3개의 일정(장기 사건은 1개)과 학기 시간표를 직접 짜며, '
                                      '계절마다 봄 무도회 같은 행사도 열립니다. '
                                      '아카데미 시절(${GameConfig.startingAge}~${GameConfig.academyEndAge}세)의 '
                                      '선택은 이후의 인연과 전직, 연대기에 남습니다.',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Color(0xFFD4C9B5),
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (!isExamStep) ...[
                      const Text(
                        '입학 첫날, 어디부터 둘러보시겠습니까?',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFE8DCC3),
                        ),
                      ),
                      const SizedBox(height: 12),
                      ..._options.map((option) {
                        final isSelected = _selectedOptionId == option.id;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: isSelected
                                ? const Color(0xFF26231C)
                                : const Color(0xFF171A27),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: _isSubmitting
                                  ? null
                                  : () => setState(
                                      () => _selectedOptionId = option.id,
                                    ),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected
                                        ? const Color(0xFFB99B61)
                                        : Colors.white12,
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            option.title,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFFE8DCC3),
                                            ),
                                          ),
                                        ),
                                        if (isSelected)
                                          const Icon(
                                            Icons.check_circle,
                                            size: 20,
                                            color: Color(0xFFB99B61),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      option.description,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFFB9B2A5),
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ] else ...[
                      const Text(
                        '입학 시험에서 어떤 선택을 하시겠습니까?',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFE8DCC3),
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...examEvent.choices.map((choice) {
                        final isSelected =
                            _selectedExamChoiceId == choice.choiceId;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: isSelected
                                ? const Color(0xFF26231C)
                                : const Color(0xFF171A27),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: _isSubmitting
                                  ? null
                                  : () => setState(
                                      () => _selectedExamChoiceId =
                                          choice.choiceId,
                                    ),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected
                                        ? const Color(0xFFB99B61)
                                        : Colors.white12,
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            choice.label,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFFE8DCC3),
                                            ),
                                          ),
                                        ),
                                        if (isSelected)
                                          const Icon(
                                            Icons.check_circle,
                                            size: 20,
                                            color: Color(0xFFB99B61),
                                          ),
                                      ],
                                    ),
                                    if (isSelected) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        choice.description ??
                                            '이 선택으로 입학 시험을 치르고 아카데미 생활을 시작합니다.',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF8CC59A),
                                          height: 1.4,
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
                    ],
                  ],
                ),
              ),
            ),
            const Divider(height: 1, color: Colors.white12),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Row(
                children: [
                  if (isExamStep)
                    OutlinedButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => setState(() => _step = 0),
                      child: const Text('견학 다시 선택'),
                    )
                  else
                    OutlinedButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => _finishPrologue(skipped: true),
                      child: const Text('프롤로그 스킵'),
                    ),
                  const Spacer(),
                  if (!isExamStep && examEvent != null)
                    FilledButton(
                      onPressed: (_selectedOptionId != null && !_isSubmitting)
                          ? () => setState(() => _step = 1)
                          : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFB99B61),
                        foregroundColor: const Color(0xFF10121B),
                      ),
                      child: const Text(
                        '다음: 입학 시험 치르기',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    )
                  else
                    FilledButton(
                      onPressed:
                          ((examEvent == null
                                  ? _selectedOptionId != null
                                  : _selectedExamChoiceId != null) &&
                              !_isSubmitting)
                          ? () => _finishPrologue(skipped: false)
                          : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFB99B61),
                        foregroundColor: const Color(0xFF10121B),
                      ),
                      child: Text(
                        _isSubmitting ? '입학 처리 중...' : '입학 시험 마치고 시작',
                        style: const TextStyle(fontWeight: FontWeight.bold),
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
}

class _OrientationOption {
  const _OrientationOption({
    required this.id,
    required this.title,
    required this.description,
    required this.flag,
    required this.chronicleText,
  });

  final String id;
  final String title;
  final String description;
  final String flag;
  final String chronicleText;
}
