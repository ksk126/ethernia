import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../data/repositories/local/local_save_repository.dart';
import '../../domain/models/account_progress.dart';
import '../../domain/services/reincarnation_service.dart';
import '../../domain/services/reincarnation_shop_service.dart';

/// 환생 재화로 영구 업그레이드 및 특성 등급을 해금하는 환생 상점 화면.
class ReincarnationShopScreen extends StatefulWidget {
  const ReincarnationShopScreen({
    super.key,
    this.saveRepository,
  });

  final SaveRepository? saveRepository;

  @override
  State<ReincarnationShopScreen> createState() =>
      _ReincarnationShopScreenState();
}

class _ReincarnationShopScreenState extends State<ReincarnationShopScreen> {
  static const ReincarnationShopService _shopService =
      ReincarnationShopService();
  static const ReincarnationService _reincarnationService =
      ReincarnationService();

  late final SaveRepository _saveRepository;
  AccountProgress? _account;
  bool _isBusy = false;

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
    });
  }

  Future<void> _purchase(ShopUpgradeDefinition item) async {
    final account = _account;
    if (account == null || _isBusy || !_shopService.canPurchase(account, item)) {
      return;
    }

    setState(() => _isBusy = true);
    try {
      final updated = _shopService.purchase(
        account: account,
        upgradeId: item.id,
      );
      await _saveRepository.saveAccountProgress(updated);
      if (!mounted) return;
      setState(() {
        _account = updated;
        _isBusy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${item.title} 강화 완료!')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('구매 실패: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = _account;

    return Scaffold(
      appBar: AppBar(title: const Text('환생 상점')),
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
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            Container(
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
                                    '보유 환생 재화: ${account.reincarnationCurrency}',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFFB99B61),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    '도감을 마지막 단계까지 완성하면 소량의 환생 재화를 획득합니다. 구매한 강화는 모든 새 인생에 영구 적용됩니다.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFFD4C9B5),
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '해금된 특성 등급: ${_shopService.describeUnlockedRarities(account)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF8CC59A),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '누적 환생: ${_reincarnationService.describePermanentBonuses(account)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFFB9B2A5),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '상점 강화 요약: ${_shopService.describeAppliedUpgrades(account)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFFB9B2A5),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            for (final category in ShopUpgradeCategory.values) ...[
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(
                                  category.label,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFE8DCC3),
                                  ),
                                ),
                              ),
                              ...ReincarnationShopService.catalog
                                  .where((item) => item.category == category)
                                  .map(
                                    (item) => _ShopItemCard(
                                      item: item,
                                      level: _shopService.levelOf(
                                        account,
                                        item.id,
                                      ),
                                      cost: _shopService.nextCost(
                                        account,
                                        item,
                                      ),
                                      isMaxed: _shopService.isMaxed(
                                        account,
                                        item,
                                      ),
                                      prerequisiteMet: _shopService
                                          .isPrerequisiteMet(account, item),
                                      canBuy:
                                          !_isBusy &&
                                          _shopService.canPurchase(
                                            account,
                                            item,
                                          ),
                                      onBuy: () => _purchase(item),
                                    ),
                                  ),
                              const SizedBox(height: 12),
                            ],
                          ],
                        ),
                      ),
                      const Divider(height: 1, color: Colors.white12),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                        child: Row(
                          children: [
                            OutlinedButton(
                              onPressed: () => context.go(AppRouter.titlePath),
                              child: const Text('타이틀로'),
                            ),
                            const Spacer(),
                            FilledButton(
                              onPressed: () =>
                                  context.go(AppRouter.characterCreationPath),
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFB99B61),
                                foregroundColor: const Color(0xFF10121B),
                              ),
                              child: const Text(
                                '새 인생 시작',
                                style: TextStyle(fontWeight: FontWeight.bold),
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

class _ShopItemCard extends StatelessWidget {
  const _ShopItemCard({
    required this.item,
    required this.level,
    required this.cost,
    required this.isMaxed,
    required this.prerequisiteMet,
    required this.canBuy,
    required this.onBuy,
  });

  final ShopUpgradeDefinition item;
  final int level;
  final int cost;
  final bool isMaxed;
  final bool prerequisiteMet;
  final bool canBuy;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final badgeText = isMaxed
        ? 'MAX'
        : item.unlocksRarity != null
        ? '미해금'
        : 'Lv.$level / ${item.maxLevel}';
    final buttonText = isMaxed
        ? '완료'
        : !prerequisiteMet
        ? '${item.requiresRarity!.label} 먼저 해금'
        : '구매 ($cost)';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isMaxed ? const Color(0xFF1B241E) : const Color(0xFF171A27),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isMaxed
              ? const Color(0xFF6B9E78)
              : prerequisiteMet
              ? const Color(0xFF6B5D41)
              : Colors.white12,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: prerequisiteMet
                            ? const Color(0xFFE8DCC3)
                            : Colors.white54,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF252638),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 11,
                          color: isMaxed
                              ? const Color(0xFF8CC59A)
                              : const Color(0xFFB99B61),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  item.description,
                  style: TextStyle(
                    fontSize: 12,
                    color: prerequisiteMet
                        ? const Color(0xFFB9B2A5)
                        : Colors.white38,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: canBuy ? onBuy : null,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB99B61),
              foregroundColor: const Color(0xFF10121B),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            child: Text(
              buttonText,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
