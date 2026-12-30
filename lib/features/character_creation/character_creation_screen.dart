import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../data/repositories/local/content_repository.dart';
import '../../data/repositories/local/local_save_repository.dart';
import '../../domain/config/game_config.dart';
import '../../domain/models/account_progress.dart';
import '../../domain/models/character_class.dart';
import '../../domain/models/race.dart';
import '../../domain/models/stats.dart';
import '../../domain/models/trait.dart';
import '../../domain/services/character_generator.dart';
import '../../domain/services/reincarnation_service.dart';
import '../../domain/services/reincarnation_shop_service.dart';

/// 구상안 4.1 순서를 따르는 캐릭터 생성 화면.
///
/// 1. 이름 입력
/// 2. 종족 선택 (능력치 보정치 없음)
/// 3. 기본 직업 선택
/// 4. 초기 능력치 후보 3개 중 선택 (합계 50, 최소 6 ~ 최대 15, 랜덤 배분)
/// 5. 주력 능력치 2개 지정 (변경 불가)
/// 6. 무작위 특성 확인 및 저장
class CharacterCreationScreen extends StatefulWidget {
  const CharacterCreationScreen({
    super.key,
    this.contentRepository,
    this.saveRepository,
    this.characterGenerator,
  });

  final ContentRepository? contentRepository;
  final SaveRepository? saveRepository;
  final CharacterGenerator? characterGenerator;

  @override
  State<CharacterCreationScreen> createState() =>
      _CharacterCreationScreenState();
}

class _CharacterCreationScreenState extends State<CharacterCreationScreen> {
  static const List<String> _stepTitles = [
    '이름 입력',
    '종족 선택',
    '직업 선택',
    '능력치 후보',
    '주력 능력치',
    '특성 · 완료',
  ];

  late final ContentRepository _contentRepository;
  late final SaveRepository _saveRepository;
  late final CharacterGenerator _generator;
  static const ReincarnationService _reincarnationService =
      ReincarnationService();
  static const ReincarnationShopService _shopService =
      ReincarnationShopService();
  final TextEditingController _nameController = TextEditingController();

  GameContentBundle? _content;
  AccountProgress? _account;
  String? _loadError;
  bool _isSaving = false;

  int _currentStep = 0;
  String _name = '';
  Race? _selectedRace;
  CharacterClass? _selectedClass;

  /// 진입 시 1회 생성하며, 캐릭터 생성마다 딱 1회만 재추첨할 수 있다.
  late List<Stats> _statCandidates;
  bool _hasRerolledStats = false;
  int? _selectedCandidateIndex;
  final List<StatType> _selectedMainStats = [];
  CharacterTrait? _rolledTrait;

  @override
  void initState() {
    super.initState();
    _contentRepository = widget.contentRepository ?? ContentRepository();
    _saveRepository = widget.saveRepository ?? LocalSaveRepository();
    _generator = widget.characterGenerator ?? CharacterGenerator();
    _statCandidates = _generator.generateStatCandidates();
    _nameController.addListener(() {
      final trimmed = _nameController.text.trim();
      if (trimmed != _name) {
        setState(() {
          _name = trimmed;
        });
      }
    });
    _loadContent();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadContent() async {
    setState(() {
      _loadError = null;
    });
    try {
      final results = await Future.wait([
        _contentRepository.loadInitialContent(),
        _saveRepository.loadAccountProgress(),
      ]);
      final bundle = results[0] as GameContentBundle;
      final account = results[1] as AccountProgress;
      if (!mounted) return;
      setState(() {
        _content = bundle;
        _account = account;
        _rolledTrait ??= _generator.rollRandomTrait(
          bundle.traits,
          unlockedRarities: account.unlockedTraitRarities,
        );
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = '콘텐츠 데이터를 불러오지 못했습니다: $error';
      });
    }
  }

  bool get _canProceed {
    return switch (_currentStep) {
      0 => _name.isNotEmpty,
      1 => _selectedRace != null,
      2 => _selectedClass != null,
      3 => _selectedCandidateIndex != null,
      4 => _selectedMainStats.length == GameConfig.mainStatSelectionCount,
      5 =>
        _selectedRace != null &&
            _selectedClass != null &&
            _selectedCandidateIndex != null &&
            _selectedMainStats.length == GameConfig.mainStatSelectionCount &&
            _rolledTrait != null &&
            !_isSaving,
      _ => false,
    };
  }

  void _toggleMainStat(StatType stat) {
    setState(() {
      if (_selectedMainStats.contains(stat)) {
        _selectedMainStats.remove(stat);
      } else if (_selectedMainStats.length < GameConfig.mainStatSelectionCount) {
        _selectedMainStats.add(stat);
      }
    });
  }

  Future<void> _completeCreation() async {
    if (!_canProceed) return;

    final race = _selectedRace!;
    final characterClass = _selectedClass!;
    final stats = _statCandidates[_selectedCandidateIndex!];
    final trait = _rolledTrait!;

    setState(() {
      _isSaving = true;
    });

    try {
      final baseCharacter = _generator.createCharacter(
        name: _name,
        race: race,
        characterClass: characterClass,
        selectedStats: stats,
        mainStats: List<StatType>.from(_selectedMainStats),
        trait: trait,
      );

      final account = await _saveRepository.loadAccountProgress();
      final applied = _reincarnationService.applyAndConsumeStartPerks(
        character: baseCharacter,
        account: account,
      );
      final character = applied.character;
      await _saveRepository.saveCurrentCharacter(character);
      await _saveRepository.saveAccountProgress(
        applied.account.copyWith(totalRuns: applied.account.totalRuns + 1),
      );

      if (!mounted) return;

      final perkSummary = applied.appliedPerkLabels.isEmpty
          ? ''
          : '\n적용된 환생·특전: ${applied.appliedPerkLabels.join(', ')}';

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF191C2B),
          title: const Text('캐릭터 생성 완료'),
          content: Text(
            '${character.name} (${race.name} · ${characterClass.name})\n'
            '${character.age}세에 왕립 아카데미에 입학했습니다.\n\n'
            '획득 특성: ${trait.name}$perkSummary\n'
            '이제 왕립 아카데미 입학 프롤로그로 이동합니다.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('아카데미 입장'),
            ),
          ],
        ),
      );

      if (!mounted) return;
      context.go(AppRouter.academyPath);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('저장 중 오류가 발생했습니다: $error')),
      );
      setState(() {
        _isSaving = false;
      });
    }
  }

  void _handleNext() {
    if (!_canProceed) return;
    if (_currentStep < _stepTitles.length - 1) {
      FocusScope.of(context).unfocus();
      setState(() {
        _currentStep++;
      });
    } else {
      _completeCreation();
    }
  }

  void _exitToTitle() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRouter.titlePath);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('캐릭터 생성'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: '타이틀로 돌아가기',
          onPressed: _isSaving ? null : _exitToTitle,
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
        child: SafeArea(
          child: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _loadError!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.redAccent),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _loadContent,
                child: const Text('다시 시도'),
              ),
            ],
          ),
        ),
      );
    }

    final bundle = _content;
    if (bundle == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            _StepHeader(
              currentStep: _currentStep,
              stepTitles: _stepTitles,
            ),
            const Divider(height: 1, color: Colors.white12),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: switch (_currentStep) {
                  0 => _buildNameStep(),
                  1 => _buildRaceStep(bundle.races),
                  2 => _buildClassStep(bundle.classes),
                  3 => _buildStatCandidatesStep(),
                  4 => _buildMainStatsStep(),
                  5 => _buildTraitSummaryStep(),
                  _ => const SizedBox.shrink(),
                },
              ),
            ),
            const Divider(height: 1, color: Colors.white12),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  FilledButton(
                    onPressed: _canProceed ? _handleNext : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFB99B61),
                      foregroundColor: const Color(0xFF10121B),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                    child: Text(
                      _currentStep == _stepTitles.length - 1
                          ? (_isSaving ? '저장 중...' : '이 인물로 이야기 시작')
                          : '다음',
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

  Widget _buildNameStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeading(
          title: '당신의 이름은 무엇입니까?',
          subtitle:
              '${GameConfig.startingAge}세에 왕립 아카데미에 입학하며 새로운 연대기가 시작됩니다.',
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _nameController,
          maxLength: 20,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => _handleNext(),
          decoration: const InputDecoration(
            labelText: '캐릭터 이름',
            hintText: '예: 에드릭, 세라, 카일',
            border: OutlineInputBorder(),
            filled: true,
            fillColor: Color(0xFF171A27),
          ),
        ),
      ],
    );
  }

  Widget _buildRaceStep(List<Race> races) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeading(
          title: '종족을 선택하세요',
          subtitle: '고유 사건과 대화 분기에 영향을 줍니다.',
        ),
        const SizedBox(height: 16),
        ...races.map((race) {
          final isSelected = _selectedRace?.id == race.id;
          return _SelectableCard(
            selected: isSelected,
            onTap: () => setState(() => _selectedRace = race),
            title: race.name,
            subtitle: race.description,
          );
        }),
      ],
    );
  }

  Widget _buildClassStep(List<CharacterClass> classes) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeading(
          title: '기본 직업을 선택하세요',
          subtitle: '시작 전투 역할과 초기 직업 이벤트의 출발점이 됩니다.',
        ),
        const SizedBox(height: 16),
        ...classes.map((characterClass) {
          final isSelected = _selectedClass?.id == characterClass.id;
          return _SelectableCard(
            selected: isSelected,
            onTap: () => setState(() => _selectedClass = characterClass),
            title: characterClass.name,
            subtitle: characterClass.description,
            badge: characterClass.roleSummary,
          );
        }),
      ],
    );
  }

  void _rerollStatCandidates() {
    if (_hasRerolledStats) return;
    setState(() {
      _statCandidates = _generator.generateStatCandidates();
      _selectedCandidateIndex = null;
      _selectedMainStats.clear();
      _hasRerolledStats = true;
    });
  }

  Widget _buildStatCandidatesStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeading(
          title: '초기 능력치 후보를 선택하세요',
          subtitle:
              '총합 ${GameConfig.initialStatTotal}포인트 · 각 능력치 '
              '${GameConfig.initialStatMin}~${GameConfig.initialStatMax} · 무작위 배분 후보 3종',
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton.icon(
            onPressed: _hasRerolledStats ? null : _rerollStatCandidates,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(
              _hasRerolledStats
                  ? '능력치 재추첨 완료 (0회 남음)'
                  : '능력치 후보 재추첨 (1회 남음)',
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...List.generate(_statCandidates.length, (index) {
          final stats = _statCandidates[index];
          final isSelected = _selectedCandidateIndex == index;
          return _StatCandidateCard(
            index: index,
            stats: stats,
            selected: isSelected,
            onTap: () => setState(() => _selectedCandidateIndex = index),
          );
        }),
      ],
    );
  }

  Widget _buildMainStatsStep() {
    final stats = _selectedCandidateIndex != null
        ? _statCandidates[_selectedCandidateIndex!]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeading(
          title: '주력 능력치 ${GameConfig.mainStatSelectionCount}개를 지정하세요',
          subtitle:
              '주력 능력치는 일반 능력치보다 빠르게 성장합니다. 선택 후 이번 인생 동안 변경할 수 없습니다.',
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF282218),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF8C7242)),
          ),
          child: Text(
            '선택됨: ${_selectedMainStats.length} / ${GameConfig.mainStatSelectionCount}'
            '${_selectedMainStats.isEmpty ? '' : '  (${_selectedMainStats.map((s) => s.label).join(', ')})'}',
            style: const TextStyle(
              color: Color(0xFFE8DCC3),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 16),
        ...StatType.values.map((stat) {
          final isSelected = _selectedMainStats.contains(stat);
          final value = stats?.getDisplayValue(stat);
          final reachedLimit =
              !isSelected &&
              _selectedMainStats.length >= GameConfig.mainStatSelectionCount;
          return _SelectableCard(
            selected: isSelected,
            disabled: reachedLimit,
            onTap: reachedLimit ? null : () => _toggleMainStat(stat),
            title:
                '${stat.label} (${stat.shortLabel})${value == null ? '' : '  —  $value'}',
            subtitle: stat.description,
            badge: isSelected ? '주력 고정' : null,
          );
        }),
      ],
    );
  }

  Widget _buildTraitSummaryStep() {
    final trait = _rolledTrait;
    final race = _selectedRace;
    final characterClass = _selectedClass;
    final stats = _selectedCandidateIndex != null
        ? _statCandidates[_selectedCandidateIndex!]
        : null;

    if (trait == null || race == null || characterClass == null || stats == null) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeading(
          title: '무작위 특성과 캐릭터 요약',
          subtitle: '운명처럼 부여된 특성을 확인하고 아카데미 입학을 확정하세요.',
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF211E2D),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFB99B61), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    '부여된 특성',
                    style: TextStyle(fontSize: 12, color: Color(0xFFB99B61)),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFB99B61).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      trait.rarity.label,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFE8DCC3),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                trait.name,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFE8DCC3),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                trait.description,
                style: const TextStyle(color: Color(0xFFD4C9B5), height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF171A27),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SummaryRow(label: '이름', value: _name),
              _SummaryRow(
                label: '입학 나이',
                value: '${GameConfig.startingAge}세 (왕립 아카데미 · 연간 루프 포함)',
              ),
              _SummaryRow(label: '종족', value: race.name),
              _SummaryRow(label: '기본 직업', value: characterClass.name),
              _SummaryRow(
                label: '주력 능력치',
                value: _selectedMainStats
                    .map((s) => '${s.label}(${s.shortLabel})')
                    .join(', '),
              ),
              const Divider(height: 24, color: Colors.white12),
              ...StatType.values.map((type) {
                final value = stats.getDisplayValue(type);
                final isMain = _selectedMainStats.contains(type);
                return _StatBarRow(
                  stat: type,
                  value: value,
                  isHighlighted: isMain,
                );
              }),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  '총합 ${stats.displayTotal}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFB99B61),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_account != null) ...[
                const Divider(height: 20, color: Colors.white12),
                Text(
                  '해금된 특성 등급: ${_shopService.describeUnlockedRarities(_account!)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFB99B61),
                  ),
                ),
                if (_account!.reincarnationLevel > 0 ||
                    _account!.permanentStatBonuses.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '영구 누적 강화: ${_reincarnationService.describePermanentBonuses(_account!)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF8CC59A),
                    ),
                  ),
                ],
                if (_shopService.describeAppliedUpgrades(_account!) !=
                    '구매한 상점 강화가 없습니다.') ...[
                  const SizedBox(height: 4),
                  Text(
                    '환생 상점 강화: ${_shopService.describeAppliedUpgrades(_account!)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF8CC59A),
                    ),
                  ),
                ],
                if (_account!.hasPendingTopGraduatePerk) ...[
                  const SizedBox(height: 4),
                  Text(
                    '예약된 수석 졸업 특전 (비누적 1회): '
                    '전 능력치 +${GameConfig.topGraduateAllStatBonus.toStringAsFixed(1)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF8CC59A),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({
    required this.currentStep,
    required this.stepTitles,
  });

  final int currentStep;
  final List<String> stepTitles;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${currentStep + 1} / ${stepTitles.length}  ·  ${stepTitles[currentStep]}',
                style: const TextStyle(
                  color: Color(0xFFB99B61),
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (currentStep + 1) / stepTitles.length,
              minHeight: 6,
              backgroundColor: const Color(0xFF252638),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFFB99B61),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.subtitle});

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
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Color(0xFFE8DCC3),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 13,
            color: Color(0xFFB9B2A5),
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _SelectableCard extends StatelessWidget {
  const _SelectableCard({
    required this.selected,
    required this.title,
    required this.subtitle,
    this.badge,
    this.onTap,
    this.disabled = false,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final String? badge;
  final VoidCallback? onTap;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected
            ? const Color(0xFF26231C)
            : (disabled ? const Color(0xFF131520) : const Color(0xFF171A27)),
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
                color: selected ? const Color(0xFFB99B61) : Colors.white12,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: disabled
                              ? Colors.white38
                              : const Color(0xFFE8DCC3),
                        ),
                      ),
                    ),
                    if (selected)
                      const Icon(
                        Icons.check_circle,
                        size: 20,
                        color: Color(0xFFB99B61),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color: disabled ? Colors.white24 : const Color(0xFFB9B2A5),
                    height: 1.4,
                  ),
                ),
                if (badge != null && badge!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF252638),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badge!,
                      style: TextStyle(
                        fontSize: 11,
                        color: selected
                            ? const Color(0xFFE8DCC3)
                            : const Color(0xFFB99B61),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatCandidateCard extends StatelessWidget {
  const _StatCandidateCard({
    required this.index,
    required this.stats,
    required this.selected,
    required this.onTap,
  });

  final int index;
  final Stats stats;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: selected ? const Color(0xFF26231C) : const Color(0xFF171A27),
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
                color: selected ? const Color(0xFFB99B61) : Colors.white12,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '후보 ${index + 1}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFE8DCC3),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '총합 ${stats.displayTotal}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFB99B61),
                      ),
                    ),
                    const Spacer(),
                    if (selected)
                      const Icon(
                        Icons.check_circle,
                        size: 20,
                        color: Color(0xFFB99B61),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                ...StatType.values.map(
                  (type) => _StatBarRow(
                    stat: type,
                    value: stats.getDisplayValue(type),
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

class _StatBarRow extends StatelessWidget {
  const _StatBarRow({
    required this.stat,
    required this.value,
    this.isHighlighted = false,
  });

  final StatType stat;
  final int value;
  final bool isHighlighted;

  @override
  Widget build(BuildContext context) {
    final ratio = (value / GameConfig.initialStatMax).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 88,
            child: Text(
              '${stat.label} ${stat.shortLabel}',
              style: TextStyle(
                fontSize: 12,
                color: isHighlighted
                    ? const Color(0xFFB99B61)
                    : const Color(0xFFD4C9B5),
                fontWeight: isHighlighted ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 8,
                backgroundColor: const Color(0xFF252638),
                valueColor: AlwaysStoppedAnimation<Color>(
                  isHighlighted
                      ? const Color(0xFFD9B466)
                      : const Color(0xFF8C7A56),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 24,
            child: Text(
              '$value',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: isHighlighted
                    ? const Color(0xFFE8DCC3)
                    : const Color(0xFFD4C9B5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: Color(0xFFB9B2A5)),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFFE8DCC3),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
