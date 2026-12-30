import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../data/repositories/local/local_save_repository.dart';
import '../../domain/config/game_config.dart';
import '../../domain/models/account_progress.dart';
import '../../domain/models/stats.dart';
import '../../domain/services/reincarnation_service.dart';
import '../../domain/services/reincarnation_shop_service.dart';
import '../../domain/services/reincarnation_tips.dart';

/// 환생(누적 로그라이크 강화) 선택 화면.
///
/// 환생을 반복할수록 선택한 능력치와 최대 HP가 계정에 영구 누적된다.
class ReincarnationScreen extends StatefulWidget {
  const ReincarnationScreen({
    super.key,
    this.saveRepository,
    this.previousCharacterId,
  });

  final SaveRepository? saveRepository;
  final String? previousCharacterId;

  @override
  State<ReincarnationScreen> createState() => _ReincarnationScreenState();
}

class _ReincarnationScreenState extends State<ReincarnationScreen> {
  static const ReincarnationService _service = ReincarnationService();
  static const ReincarnationShopService _shopService =
      ReincarnationShopService();

  late final SaveRepository _saveRepository;
  AccountProgress? _account;
  StatType? _selectedStat;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _saveRepository = widget.saveRepository ?? LocalSaveRepository();
    _load();
  }

  Future<void> _load() async {
    final account = await _saveRepository.loadAccountProgress();
    if (!mounted) return;
    setState(() {
      _account = account;
      _selectedStat = account.activeReincarnationBonus?.selectedBonusStat;
    });
  }

  Future<void> _confirmReincarnation() async {
    final account = _account;
    final selectedStat = _selectedStat;
    if (account == null || selectedStat == null || _isSaving) return;
    if (!_service.canReincarnate(account)) return;

    setState(() => _isSaving = true);
    try {
      final updated = _service.selectReincarnationBonus(
        account: account,
        previousCharacterId: widget.previousCharacterId ?? 'previous_run',
        selectedStat: selectedStat,
      );
      await _saveRepository.saveAccountProgress(updated);
      if (!mounted) return;
      context.go(AppRouter.characterCreationPath);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('환생 처리 중 오류: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = _account;

    return Scaffold(
      appBar: AppBar(title: const Text('환생')),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF211E33),
              Color(0xFF10121B),
              Color(0xFF0A0C12),
            ],
          ),
        ),
        child: account == null
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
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
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF171A27),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFF8C7242),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '보유 환생 재화: ${account.reincarnationCurrency}  ·  필요: ${GameConfig.reincarnationCost}',
                                      style: const TextStyle(
                                        color: Color(0xFFB99B61),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '환생을 반복할수록 선택한 능력치가 +${GameConfig.reincarnationStatBonus.toStringAsFixed(1)}씩 영구 누적되며(능력치당 최대 +${GameConfig.reincarnationStatCap.toStringAsFixed(1)}), 최대 HP도 환생 레벨당 +${GameConfig.reincarnationHpBonusPerLevel}씩 영구 상승합니다.',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFFD4C9B5),
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      '현재 누적 강화: ${_service.describePermanentBonuses(account)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF8CC59A),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '해금된 특성 등급: ${_shopService.describeUnlockedRarities(account)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFFB9B2A5),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '상점 강화: ${_shopService.describeAppliedUpgrades(account)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFFB9B2A5),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    OutlinedButton.icon(
                                      onPressed: () async {
                                        await context.push(
                                          AppRouter.reincarnationShopPath,
                                        );
                                        if (mounted) {
                                          await _load();
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.storefront_outlined,
                                        size: 16,
                                      ),
                                      label: const Text(
                                        '환생 상점 열기 (능력치·특성 등급 해금)',
                                      ),
                                    ),
                                    if (account.hasPendingTopGraduatePerk) ...[
                                      const SizedBox(height: 6),
                                      const Text(
                                        '※ 수석 졸업 특전(다음 인생 1회 전 능력치 보너스)도 함께 예약되어 있습니다.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF8CC59A),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                              const Text(
                                '영구 누적 강화할 능력치 1개를 선택하세요',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFE8DCC3),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '선택한 능력치 +${GameConfig.reincarnationStatBonus.toStringAsFixed(1)} 영구 누적 · 최대 HP +${GameConfig.reincarnationHpBonusPerLevel}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFFB9B2A5),
                                ),
                              ),
                              const SizedBox(height: 12),
                              ...StatType.values.map((stat) {
                                final isSelected = _selectedStat == stat;
                                final currentPermanent =
                                    account.permanentStatBonuses[stat] ?? 0.0;
                                final nextPermanent =
                                    (currentPermanent +
                                            GameConfig.reincarnationStatBonus)
                                        .clamp(
                                          0.0,
                                          GameConfig.reincarnationStatCap,
                                        );
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Material(
                                    color: isSelected
                                        ? const Color(0xFF26231C)
                                        : const Color(0xFF171A27),
                                    borderRadius: BorderRadius.circular(12),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () =>
                                          setState(() => _selectedStat = stat),
                                      child: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: isSelected
                                                ? const Color(0xFFB99B61)
                                                : Colors.white12,
                                            width: isSelected ? 1.5 : 1,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    '${stat.label} (${stat.shortLabel}) '
                                                    '+${GameConfig.reincarnationStatBonus.toStringAsFixed(1)}',
                                                    style: const TextStyle(
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Color(0xFFE8DCC3),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '현재 누적 +${currentPermanent.toStringAsFixed(1)} → 강화 후 +${nextPermanent.toStringAsFixed(1)}  ·  ${stat.description}',
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: Color(0xFFB9B2A5),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (isSelected)
                                              const Icon(
                                                Icons.check_circle,
                                                color: Color(0xFFB99B61),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                              const SizedBox(height: 12),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF141826),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.white12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      '다음 생을 위한 팁 · 진실의 단서',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFFB99B61),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    ...ReincarnationTips.getTipsForAccount(
                                      account,
                                    ).map(
                                      (tip) => Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 6,
                                        ),
                                        child: Text(
                                          '• $tip',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFFD4C9B5),
                                            height: 1.4,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                '※ 선택형 보상형 광고 환생은 추후 SDK 연동 단계에서 추가됩니다.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white38,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Divider(height: 1, color: Colors.white12),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                        child: Row(
                          children: [
                            OutlinedButton(
                              onPressed: () =>
                                  context.go(AppRouter.titlePath),
                              child: const Text('타이틀로'),
                            ),
                            const Spacer(),
                            FilledButton(
                              onPressed:
                                  (_selectedStat != null &&
                                      _service.canReincarnate(account) &&
                                      !_isSaving)
                                  ? _confirmReincarnation
                                  : null,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFB99B61),
                                foregroundColor: const Color(0xFF10121B),
                              ),
                              child: Text(
                                _service.canReincarnate(account)
                                    ? '환생하고 새 인생 시작'
                                    : '환생 재화 부족',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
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
    );
  }
}
