import '../config/game_config.dart';
import '../models/account_progress.dart';
import '../models/character.dart';
import '../models/stats.dart';

/// 환생 특전 및 수석 졸업 특전 적용/소모 서비스 (구상안 5.3, 12장).
///
/// 핵심 규칙:
/// - 환생 특전은 영구 중첩되지 않으며 새 선택 시 이전 특전을 대체한다.
/// - 수석 졸업 특전도 다음 인생 1회에만 적용되고 영구 누적되지 않는다.
class ReincarnationService {
  const ReincarnationService();

  int currencyRewardForStatus(RunStatus status) {
    return switch (status) {
      RunStatus.ended => GameConfig.rewardCurrencyEnding,
      RunStatus.retired => GameConfig.rewardCurrencyRetired,
      RunStatus.died => GameConfig.rewardCurrencyDied,
      RunStatus.active => 0,
    };
  }

  /// 인생 종료 시 환생 재화 지급 및 수석 졸업 특전 갱신.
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

  /// 환생 재화를 소모해 다음 인생에 적용할 단일 능력치 보너스를 설정한다.
  ///
  /// 기존 [AccountProgress.activeReincarnationBonus]가 있더라도 중첩하지 않고 교체한다.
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
      reincarnationHistory: [...account.reincarnationHistory, record],
    );
  }

  /// 새 캐릭터 생성 시 보류 중인 환생·수석 졸업 특전을 1회 적용하고 계정에서 소모한다.
  ({
    Character character,
    AccountProgress account,
    List<String> appliedPerkLabels,
  }) applyAndConsumeStartPerks({
    required Character character,
    required AccountProgress account,
  }) {
    var stats = character.stats;
    final flags = Set<String>.from(character.flags);
    final labels = <String>[];

    final reincarnation = account.activeReincarnationBonus;
    if (reincarnation != null) {
      stats = stats.addDelta(
        reincarnation.selectedBonusStat,
        reincarnation.bonusValue,
      );
      labels.add(
        '환생 특전: ${reincarnation.selectedBonusStat.label} '
        '+${reincarnation.bonusValue.toStringAsFixed(1)}',
      );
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
        : character.copyWith(stats: stats, flags: flags);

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
}
