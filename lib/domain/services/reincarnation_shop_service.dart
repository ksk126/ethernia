import '../models/account_progress.dart';
import '../models/stats.dart';
import '../models/trait.dart';

/// 환생 상점 업그레이드 분류.
enum ShopUpgradeCategory {
  stat('기본 능력치'),
  efficiency('생존 · 전투 효율'),
  traitUnlock('특성 등급 해금');

  const ShopUpgradeCategory(this.label);

  final String label;
}

/// 환생 상점 상품 정의.
class ShopUpgradeDefinition {
  const ShopUpgradeDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.maxLevel,
    required this.baseCost,
    required this.costStep,
    this.perLevelValue = 0,
    this.statTarget,
    this.unlocksRarity,
    this.requiresRarity,
  });

  final String id;
  final String title;
  final String description;
  final ShopUpgradeCategory category;
  final int maxLevel;
  final int baseCost;
  final int costStep;
  final double perLevelValue;
  final StatType? statTarget;
  final TraitRarity? unlocksRarity;
  final TraitRarity? requiresRarity;
}

/// 전투 시 환생 상점으로부터 적용되는 보정 묶음.
class ShopCombatModifiers {
  const ShopCombatModifiers({
    this.bonusMaxHp = 0,
    this.vitHpMultiplierBonus = 0.0,
    this.atkMultiplierBonus = 0.0,
    this.defVitMultiplierBonus = 0.0,
    this.reviveHealRatioBonus = 0.0,
  });

  final int bonusMaxHp;
  final double vitHpMultiplierBonus;
  final double atkMultiplierBonus;
  final double defVitMultiplierBonus;
  final double reviveHealRatioBonus;
}

/// 환생 상점 구매 및 영구 강화 적용을 담당하는 순수 도메인 서비스.
class ReincarnationShopService {
  const ReincarnationShopService();

  static const String statStrId = 'stat_str';
  static const String statVitId = 'stat_vit';
  static const String statDexId = 'stat_dex';
  static const String statIntId = 'stat_int';
  static const String statWisId = 'stat_wis';
  static const String hpEfficiencyId = 'hp_efficiency';
  static const String vitalBaseHpId = 'vital_base_hp';
  static const String attackEfficiencyId = 'attack_efficiency';
  static const String defenseEfficiencyId = 'defense_efficiency';
  static const String startGoldId = 'start_gold';
  static const String reviveEfficiencyId = 'revive_efficiency';
  static const String unlockRareTraitsId = 'unlock_rare_traits';
  static const String unlockEpicTraitsId = 'unlock_epic_traits';

  static const List<ShopUpgradeDefinition> catalog = [
    ShopUpgradeDefinition(
      id: statStrId,
      title: '힘 기본 강화 [+0.5]',
      description: '새 인생 시작 시 힘(STR)을 레벨당 +0.5 영구 증가시킵니다.',
      category: ShopUpgradeCategory.stat,
      maxLevel: 15,
      baseCost: 8,
      costStep: 6,
      perLevelValue: 0.5,
      statTarget: StatType.strength,
    ),
    ShopUpgradeDefinition(
      id: statVitId,
      title: '체력 기본 강화 [+0.5]',
      description: '새 인생 시작 시 체력(VIT)을 레벨당 +0.5 영구 증가시킵니다.',
      category: ShopUpgradeCategory.stat,
      maxLevel: 15,
      baseCost: 8,
      costStep: 6,
      perLevelValue: 0.5,
      statTarget: StatType.vitality,
    ),
    ShopUpgradeDefinition(
      id: statDexId,
      title: '민첩 기본 강화 [+0.5]',
      description: '새 인생 시작 시 민첩(DEX)을 레벨당 +0.5 영구 증가시킵니다.',
      category: ShopUpgradeCategory.stat,
      maxLevel: 15,
      baseCost: 8,
      costStep: 6,
      perLevelValue: 0.5,
      statTarget: StatType.dexterity,
    ),
    ShopUpgradeDefinition(
      id: statIntId,
      title: '지능 기본 강화 [+0.5]',
      description: '새 인생 시작 시 지능(INT)을 레벨당 +0.5 영구 증가시킵니다.',
      category: ShopUpgradeCategory.stat,
      maxLevel: 15,
      baseCost: 8,
      costStep: 6,
      perLevelValue: 0.5,
      statTarget: StatType.intelligence,
    ),
    ShopUpgradeDefinition(
      id: statWisId,
      title: '정신력 기본 강화 [+0.5]',
      description: '새 인생 시작 시 정신력(WIS)을 레벨당 +0.5 영구 증가시킵니다.',
      category: ShopUpgradeCategory.stat,
      maxLevel: 15,
      baseCost: 8,
      costStep: 6,
      perLevelValue: 0.5,
      statTarget: StatType.wisdom,
    ),
    ShopUpgradeDefinition(
      id: hpEfficiencyId,
      title: '체력 효율 업그레이드 [+0.4]',
      description: '전투 시 체력(VIT) 1당 최대 HP 상승 계수를 +0.4씩 영구 증가시킵니다.',
      category: ShopUpgradeCategory.efficiency,
      maxLevel: 15,
      baseCost: 10,
      costStep: 8,
      perLevelValue: 0.4,
    ),
    ShopUpgradeDefinition(
      id: vitalBaseHpId,
      title: '생명력 그릇 확장 [+8.0]',
      description: '전투 시작 시 기본 최대 HP를 레벨당 +8 영구 증가시킵니다.',
      category: ShopUpgradeCategory.efficiency,
      maxLevel: 15,
      baseCost: 10,
      costStep: 7,
      perLevelValue: 8.0,
    ),
    ShopUpgradeDefinition(
      id: attackEfficiencyId,
      title: '공격 효율 업그레이드 [+0.1]',
      description: '전투 시 주력 공격 능력치 계수를 레벨당 +0.1씩 영구 증가시킵니다.',
      category: ShopUpgradeCategory.efficiency,
      maxLevel: 10,
      baseCost: 12,
      costStep: 9,
      perLevelValue: 0.1,
    ),
    ShopUpgradeDefinition(
      id: defenseEfficiencyId,
      title: '방어 효율 업그레이드 [+0.1]',
      description: '전투 시 체력(VIT) 방어 계수를 레벨당 +0.1씩 영구 증가시킵니다.',
      category: ShopUpgradeCategory.efficiency,
      maxLevel: 10,
      baseCost: 12,
      costStep: 9,
      perLevelValue: 0.1,
    ),
    ShopUpgradeDefinition(
      id: startGoldId,
      title: '초기 자금 지원 [+15G]',
      description: '새 인생 시작 시 보유 골드를 레벨당 +15G 영구 증가시킵니다.',
      category: ShopUpgradeCategory.efficiency,
      maxLevel: 10,
      baseCost: 8,
      costStep: 6,
      perLevelValue: 15.0,
    ),
    ShopUpgradeDefinition(
      id: reviveEfficiencyId,
      title: '회복 효율 업그레이드 [+5%]',
      description: '자동 부활 체력 아이템의 회복 비율을 레벨당 +5% 영구 증가시킵니다.',
      category: ShopUpgradeCategory.efficiency,
      maxLevel: 6,
      baseCost: 14,
      costStep: 10,
      perLevelValue: 0.05,
    ),
    ShopUpgradeDefinition(
      id: unlockRareTraitsId,
      title: '희귀 특성 해금',
      description: '캐릭터 생성 무작위 특성 풀에 [희귀] 등급 특성을 영구 추가합니다.',
      category: ShopUpgradeCategory.traitUnlock,
      maxLevel: 1,
      baseCost: 35,
      costStep: 0,
      unlocksRarity: TraitRarity.rare,
    ),
    ShopUpgradeDefinition(
      id: unlockEpicTraitsId,
      title: '전설 특성 해금',
      description: '희귀 해금 이후 무작위 특성 풀에 [전설] 등급 특성을 영구 추가합니다.',
      category: ShopUpgradeCategory.traitUnlock,
      maxLevel: 1,
      baseCost: 75,
      costStep: 0,
      unlocksRarity: TraitRarity.epic,
      requiresRarity: TraitRarity.rare,
    ),
  ];

  ShopUpgradeDefinition findById(String id) {
    return catalog.firstWhere((item) => item.id == id);
  }

  int levelOf(AccountProgress account, String upgradeId) {
    final item = findById(upgradeId);
    if (item.unlocksRarity != null) {
      return account.unlockedTraitRarities.contains(item.unlocksRarity) ? 1 : 0;
    }
    return account.shopUpgradeLevels[upgradeId] ?? 0;
  }

  bool isMaxed(AccountProgress account, ShopUpgradeDefinition item) {
    return levelOf(account, item.id) >= item.maxLevel;
  }

  bool isPrerequisiteMet(AccountProgress account, ShopUpgradeDefinition item) {
    if (item.requiresRarity == null) return true;
    return account.unlockedTraitRarities.contains(item.requiresRarity);
  }

  int nextCost(AccountProgress account, ShopUpgradeDefinition item) {
    final level = levelOf(account, item.id);
    return item.baseCost + (level * item.costStep);
  }

  bool canPurchase(AccountProgress account, ShopUpgradeDefinition item) {
    if (isMaxed(account, item)) return false;
    if (!isPrerequisiteMet(account, item)) return false;
    return account.reincarnationCurrency >= nextCost(account, item);
  }

  AccountProgress purchase({
    required AccountProgress account,
    required String upgradeId,
  }) {
    final item = findById(upgradeId);
    if (isMaxed(account, item)) {
      throw StateError('Upgrade "$upgradeId" is already at max level.');
    }
    if (!isPrerequisiteMet(account, item)) {
      throw StateError('Prerequisite not met for upgrade "$upgradeId".');
    }
    final cost = nextCost(account, item);
    if (account.reincarnationCurrency < cost) {
      throw StateError('Not enough reincarnation currency.');
    }

    final updatedRarities = Set<TraitRarity>.from(account.unlockedTraitRarities);
    final updatedLevels = Map<String, int>.from(account.shopUpgradeLevels);
    if (item.unlocksRarity != null) {
      updatedRarities.add(item.unlocksRarity!);
    } else {
      updatedLevels[upgradeId] = (updatedLevels[upgradeId] ?? 0) + 1;
    }

    return account.copyWith(
      reincarnationCurrency: account.reincarnationCurrency - cost,
      shopUpgradeLevels: updatedLevels,
      unlockedTraitRarities: updatedRarities,
    );
  }

  Map<StatType, double> startStatBonusesFor(AccountProgress account) {
    final bonuses = <StatType, double>{};
    for (final item in catalog) {
      final stat = item.statTarget;
      if (stat == null) continue;
      final level = levelOf(account, item.id);
      if (level > 0) {
        bonuses[stat] = (bonuses[stat] ?? 0.0) + level * item.perLevelValue;
      }
    }
    return bonuses;
  }

  int startGoldBonusFor(AccountProgress account) {
    final item = findById(startGoldId);
    return (levelOf(account, startGoldId) * item.perLevelValue).round();
  }

  ShopCombatModifiers combatModifiersFor(AccountProgress account) {
    return ShopCombatModifiers(
      bonusMaxHp: (levelOf(account, vitalBaseHpId) *
              findById(vitalBaseHpId).perLevelValue)
          .round(),
      vitHpMultiplierBonus: levelOf(account, hpEfficiencyId) *
          findById(hpEfficiencyId).perLevelValue,
      atkMultiplierBonus: levelOf(account, attackEfficiencyId) *
          findById(attackEfficiencyId).perLevelValue,
      defVitMultiplierBonus: levelOf(account, defenseEfficiencyId) *
          findById(defenseEfficiencyId).perLevelValue,
      reviveHealRatioBonus: levelOf(account, reviveEfficiencyId) *
          findById(reviveEfficiencyId).perLevelValue,
    );
  }

  String describeUnlockedRarities(AccountProgress account) {
    final ordered = TraitRarity.values
        .where(account.unlockedTraitRarities.contains)
        .map((r) => r.label)
        .toList();
    return ordered.join(' · ');
  }

  String describeAppliedUpgrades(AccountProgress account) {
    final parts = <String>[];
    for (final item in catalog) {
      if (item.unlocksRarity != null) continue;
      final level = levelOf(account, item.id);
      if (level <= 0) continue;
      final total = level * item.perLevelValue;
      if (item.id == reviveEfficiencyId) {
        parts.add('회복 효율 +${(total * 100).round()}%');
      } else if (item.id == startGoldId) {
        parts.add('시작 골드 +${total.round()}G');
      } else if (item.id == vitalBaseHpId) {
        parts.add('기본 HP +${total.round()}');
      } else if (item.id == hpEfficiencyId) {
        parts.add('체력 효율 +${total.toStringAsFixed(1)}');
      } else if (item.id == attackEfficiencyId) {
        parts.add('공격 효율 +${total.toStringAsFixed(1)}');
      } else if (item.id == defenseEfficiencyId) {
        parts.add('방어 효율 +${total.toStringAsFixed(1)}');
      } else if (item.statTarget != null) {
        parts.add('${item.statTarget!.shortLabel} +${total.toStringAsFixed(1)}');
      }
    }
    if (parts.isEmpty) {
      return '구매한 상점 강화가 없습니다.';
    }
    return parts.join(' · ');
  }
}
