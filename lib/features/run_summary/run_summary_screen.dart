import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../domain/config/game_config.dart';
import '../../domain/models/character.dart';
import '../../domain/models/stats.dart';
import '../../domain/services/reincarnation_service.dart';
import '../../domain/services/reincarnation_shop_service.dart';
import '../../domain/services/reincarnation_tips.dart';
import '../../domain/services/run_ending_service.dart';

/// 엔딩·사망·은퇴 결과 요약 화면 (구상안 11장).
class RunSummaryScreen extends StatelessWidget {
  const RunSummaryScreen({super.key, this.result});

  static const ReincarnationService _reincarnationService =
      ReincarnationService();
  static const ReincarnationShopService _shopService =
      ReincarnationShopService();

  final RunEndingResult? result;

  @override
  Widget build(BuildContext context) {
    final summary = result;
    if (summary == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('인생 요약')),
        body: Center(
          child: FilledButton(
            onPressed: () => context.go(AppRouter.titlePath),
            child: const Text('타이틀로 이동'),
          ),
        ),
      );
    }

    final character = summary.character;
    final (badgeLabel, badgeColor) = switch (character.runStatus) {
      RunStatus.ended => (
        summary.endingTitle ?? '엔딩 달성',
        const Color(0xFFB99B61),
      ),
      RunStatus.retired => ('은퇴', const Color(0xFF8AA4D6)),
      RunStatus.died => ('사망', const Color(0xFFD97757)),
      RunStatus.active => ('진행 중', Colors.white54),
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('연대기의 마침표'),
        automaticallyImplyLeading: false,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF212032),
              Color(0xFF10121B),
              Color(0xFF0A0C12),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: badgeColor),
                          ),
                          child: Text(
                            badgeLabel,
                            style: TextStyle(
                              color: badgeColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF252638),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            summary.archived
                                ? '보관함 등록됨'
                                : '일반 보관함 미등록 (도감 유지)',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFD4C9B5),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '${character.name} · 향년 ${character.age}세',
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFE8DCC3),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF171A27),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF6B5D41)),
                      ),
                      child: Text(
                        summary.summaryNarrative,
                        style: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFFE8DCC3),
                          height: 1.6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: StatType.values.map((stat) {
                        final isMain = character.isMainStat(stat);
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: isMain
                                ? const Color(0xFFB99B61).withValues(alpha: 0.2)
                                : const Color(0xFF252638),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${stat.label} ${character.stats.getDisplayValue(stat)}',
                            style: const TextStyle(color: Color(0xFFE8DCC3)),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF141724),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '이번 생 종료 보상: +${summary.currencyEarned}  ·  도감 완성 보상: +${summary.codexCurrencyEarned}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFFB99B61),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '보유 환생 재화: ${summary.account.reincarnationCurrency} (환생 각성 필요: ${GameConfig.reincarnationCost})',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFD4C9B5),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '누적 강화 현황: ${_reincarnationService.describePermanentBonuses(summary.account)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF8CC59A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '해금된 특성 등급: ${_shopService.describeUnlockedRarities(summary.account)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFB9B2A5),
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            '사망하거나 은퇴해도 도감을 완성해 모은 재화는 계정에 남아 환생 상점에서 영구 강화할 수 있습니다.',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white54,
                            ),
                          ),
                          if (summary.account.hasPendingTopGraduatePerk) ...[
                            const SizedBox(height: 4),
                            const Text(
                              '수석 졸업 특전 예약됨: 다음 새 인생 1회 전 능력치 보너스',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF8CC59A),
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Text(
                            ReincarnationTips.getTipsForAccount(
                              summary.account,
                            ).first,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFB9B2A5),
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () =>
                            context.push(AppRouter.reincarnationShopPath),
                        icon: const Icon(Icons.storefront_outlined),
                        label: const Text(
                          '환생 상점 열기 (능력치·특성 등급 해금)',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFB99B61),
                          foregroundColor: const Color(0xFF10121B),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed:
                            summary.account.reincarnationCurrency >=
                                GameConfig.reincarnationCost
                            ? () => context.go(
                                AppRouter.reincarnationPath,
                                extra: character.id,
                              )
                            : null,
                        icon: const Icon(Icons.auto_awesome),
                        label: const Text('환생 각성 선택 (+1.5 영구 누적)'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => context.go(AppRouter.titlePath),
                            child: const Text('타이틀로'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () =>
                                context.go(AppRouter.characterCreationPath),
                            child: const Text('새 인생 시작'),
                          ),
                        ),
                      ],
                    ),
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
