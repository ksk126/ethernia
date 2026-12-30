import '../config/game_config.dart';
import '../models/account_progress.dart';
import '../models/character.dart';
import '../models/stats.dart';
import 'reincarnation_shop_service.dart';

/// 누적 로그라이크 환생 강화 및 수석 졸업 특전 서비스.
///
/// - 환생 시 선택한 능력치 보너스가 계정 단위로 **영구 누적**되며,
///   환생 레벨이 올라 최대 HP도 영구 상승한다.
/// - 환생 상점에서 구매한 영구 업그레이드(능력치·효율·초기 자금)도 함께 적용된다.
/// - 수석 졸업 특전은 다음 인생 1회에만 적용된다.
class ReincarnationService {
  const ReincarnationService({
    this._shopService = const ReincarnationShopService(),
  });

  final ReincarnationShopService _shopService;

  int currencyRewardForStatus(RunStatus status) {
    return switch (status) {
      RunStatus.ended => GameConfig.rewardCurrencyEnding,
      RunStatus.retired => GameConfig.rewardCurrencyRetired,
      RunStatus.died => GameConfig.rewardCurrencyDied,
      RunStatus.active => 0,
    };
  }

  int permanentHpBonusFor(AccountProgress account) {
    return account.reincarnationLevel * GameConfig.reincarnationHpBonusPerLevel +
        _shopService.combatModifiersFor(account).bonusMaxHp;
  }

  /// 인생 종료 시 환생 재화 지급 및 수석 졸업 특전 예약.
  AccountProgress grantPostRunRewards({
    required AccountProgress account,
    required Character finishedCharacter,
  }) {
    final earned = currencyRewardForStatus(finishedCharacter.runStatus);
    return account.copyWith(
      reincarnationCurrency: account.reincarnationCurrency + earned,
      hasPendingTopGraduatePerk: finishedCharacter.isAcademyTopGraduate,
    );
  }

  bool canReincarnate(AccountProgress account) {
    return account.reincarnationCurrency >= GameConfig.reincarnationCost;
  }

  /// 환생 재화를 소모해 선택한 능력치를 영구 누적 강화하고 환생 레벨을 1 올린다.
  AccountProgress selectReincarnationBonus({
    required AccountProgress account,
    required String previousCharacterId,
    required StatType selectedStat,
    bool adRewardFlag = false,
  }) {
    final cost = adRewardFlag ? 0 : GameConfig.reincarnationCost;
    if (!adRewardFlag && account.reincarnationCurrency < cost) {
      throw StateError('Not enough reincarnation currency.');
    }

    final updatedPermanent = Map<StatType, double>.from(
      account.permanentStatBonuses,
    );
    final currentBonus = updatedPermanent[selectedStat] ?? 0.0;
    final nextBonus = (currentBonus + GameConfig.reincarnationStatBonus).clamp(
      0.0,
      GameConfig.reincarnationStatCap,
    );
    updatedPermanent[selectedStat] = nextBonus;

    final record = ReincarnationRecord(
      previousCharacterId: previousCharacterId,
      selectedBonusStat: selectedStat,
      bonusValue: GameConfig.reincarnationStatBonus,
      resourceCost: cost,
      adRewardFlag: adRewardFlag,
    );

    return account.copyWith(
      reincarnationCurrency: account.reincarnationCurrency - cost,
      activeReincarnationBonus: record,
      permanentStatBonuses: updatedPermanent,
      reincarnationLevel: account.reincarnationLevel + 1,
      reincarnationHistory: [...account.reincarnationHistory, record],
    );
  }

  /// 새 캐릭터 생성 시 영구 환생 누적 보너스를 유지한 채 적용하고,
  /// 1회성 수석 졸업 특전만 소모한다.
  ({
    Character character,
    AccountProgress account,
    List<String> appliedPerkLabels,
  }) applyAndConsumeStartPerks({
    required Character character,
    required AccountProgress account,
  }) {
    var stats = character.stats;
    var gold = character.gold;
    final flags = Set<String>.from(character.flags);
    final labels = <String>[];

    if (account.permanentStatBonuses.isNotEmpty) {
      final parts = <String>[];
      for (final stat in StatType.values) {
        final bonus = account.permanentStatBonuses[stat] ?? 0.0;
        if (bonus > 0) {
          stats = stats.addDelta(stat, bonus);
          parts.add('${stat.shortLabel} +${bonus.toStringAsFixed(1)}');
        }
      }
      if (parts.isNotEmpty) {
        labels.add(
          '누적 환생 Lv.${account.reincarnationLevel} (${parts.join(', ')}, '
          '최대 HP +${account.reincarnationLevel * GameConfig.reincarnationHpBonusPerLevel})',
        );
      }
    }

    final shopStatBonuses = _shopService.startStatBonusesFor(account);
    for (final entry in shopStatBonuses.entries) {
      stats = stats.addDelta(entry.key, entry.value);
    }
    final shopGoldBonus = _shopService.startGoldBonusFor(account);
    if (shopGoldBonus > 0) {
      gold += shopGoldBonus;
    }
    final shopSummary = _shopService.describeAppliedUpgrades(account);
    if (shopSummary != '구매한 상점 강화가 없습니다.') {
      labels.add('환생 상점 ($shopSummary)');
    }

    if (account.hasPendingTopGraduatePerk) {
      for (final stat in StatType.values) {
        stats = stats.addDelta(stat, GameConfig.topGraduateAllStatBonus);
      }
      flags.add(GameConfig.academyTopGraduatePerkFlag);
      labels.add(
        '수석 졸업 특전: 전 능력치 +${GameConfig.topGraduateAllStatBonus.toStringAsFixed(1)}',
      );
    }

    final updatedCharacter = labels.isEmpty
        ? character
        : character.copyWith(stats: stats, gold: gold, flags: flags);

    final updatedAccount = account.copyWith(
      clearActiveReincarnationBonus: true,
      hasPendingTopGraduatePerk: false,
    );

    return (
      character: updatedCharacter,
      account: updatedAccount,
      appliedPerkLabels: labels,
    );
  }

  String describePermanentBonuses(AccountProgress account) {
    if (account.reincarnationLevel == 0 &&
        account.permanentStatBonuses.isEmpty) {
      return '아직 누적된 환생 강화가 없습니다.';
    }
    final statParts = StatType.values
        .where((stat) => (account.permanentStatBonuses[stat] ?? 0) > 0)
        .map(
          (stat) =>
              '${stat.label} +${account.permanentStatBonuses[stat]!.toStringAsFixed(1)}',
        )
        .toList();
    final hpBonus = permanentHpBonusFor(account);
    final joined = statParts.isEmpty ? '없음' : statParts.join(' · ');
    return '환생 Lv.${account.reincarnationLevel} · 최대 HP +$hpBonus · $joined';
  }
}
