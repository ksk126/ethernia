import 'dart:math';

import '../config/game_config.dart';
import '../models/character.dart';
import '../models/stats.dart';
import 'random_provider.dart';

/// 구상안 7.1 연령 구간.
enum AgeBand {
  growth('성장기'),
  mildDecline('완만한 하락'),
  heavyDecline('노화 심화'),
  elderDecline('고령기');

  const AgeBand(this.label);

  final String label;
}

/// 한 해의 성장·노화 적용 결과.
class AgingResult {
  AgingResult({
    required this.character,
    required this.ageBand,
    required Map<StatType, double> deltas,
    required this.naturalDeathOccurred,
  }) : deltas = Map.unmodifiable(deltas);

  final Character character;
  final AgeBand ageBand;
  final Map<StatType, double> deltas;
  final bool naturalDeathOccurred;
}

/// 연령별 성장·노화 및 고령 자연사 판정 서비스 (구상안 4.4, 7.1~7.4).
///
/// 모든 변화량은 내부 `double`로 누적 계산하며, 주력 능력치 2개는
/// 성장기 동안 일반 능력치보다 높은 가중치(2.0 vs 1.0)를 받는다.
class AgingService {
  AgingService({RandomProvider? randomProvider})
    : _random = randomProvider ?? RandomProvider();

  final RandomProvider _random;

  AgeBand getAgeBand(int age) {
    if (age <= GameConfig.growthPhaseEndAge) {
      return AgeBand.growth;
    }
    if (age <= GameConfig.mildAgingEndAge) {
      return AgeBand.mildDecline;
    }
    if (age <= GameConfig.heavyAgingEndAge) {
      return AgeBand.heavyDecline;
    }
    return AgeBand.elderDecline;
  }

  /// 나이에 따른 연간 성장·노화 효과를 [character]에 적용한다.
  AgingResult applyAnnualAging(Character character) {
    final band = getAgeBand(character.age);
    var stats = character.stats;
    final deltas = <StatType, double>{};

    final hasGenius = character.traitIds.contains('genius');
    final hasHardWorker = character.traitIds.contains('hard_worker');
    final hasIndomitable = character.traitIds.contains('indomitable_vitality');
    final hasIronWill = character.traitIds.contains('iron_will');

    for (final stat in StatType.values) {
      final isMain = character.isMainStat(stat);
      final noise = (_random.nextDouble() * 2) - 1; // [-1.0, 1.0]
      double delta;

      if (band == AgeBand.growth) {
        final weight = isMain
            ? GameConfig.mainStatGrowthWeight
            : GameConfig.secondaryStatGrowthWeight;
        var base =
            GameConfig.baseGrowthPerYear + (noise * GameConfig.growthVariance);
        if (hasGenius) base *= 1.1;
        if (hasHardWorker) base *= 1.08;
        delta = max(0.05, base) * weight;
      } else {
        final baseDecline = switch (band) {
          AgeBand.mildDecline => GameConfig.baseDecline30To49,
          AgeBand.heavyDecline => GameConfig.baseDecline50To69,
          AgeBand.elderDecline => GameConfig.baseDecline70Plus,
          AgeBand.growth => 0.0,
        };
        var rawLoss = baseDecline + (noise * GameConfig.agingVariance);
        // 정신력·지능은 신체 능력보다 하락을 완만하게 유지하는 테스트 제안 규칙.
        if (stat == StatType.intelligence || stat == StatType.wisdom) {
          rawLoss *= 0.6;
        }
        if (stat == StatType.vitality && hasIndomitable) {
          rawLoss *= 0.7;
        }
        if (stat == StatType.wisdom && hasIronWill) {
          rawLoss *= 0.7;
        }
        final clampedLoss = rawLoss.clamp(0.02, 1.2);
        delta = -clampedLoss;
      }

      final nextValue = max(
        GameConfig.minStatFloor,
        stats.getValue(stat) + delta,
      );
      final applied = nextValue - stats.getValue(stat);
      stats = stats.withValue(stat, nextValue);
      deltas[stat] = applied;
    }

    var naturalDeathOccurred = false;
    if (character.age >= GameConfig.naturalDeathCheckStartAge) {
      final yearsPast = character.age - GameConfig.naturalDeathCheckStartAge;
      final deathChance = (GameConfig.naturalDeathBaseChance +
              yearsPast * GameConfig.naturalDeathAnnualIncrease)
          .clamp(0.0, 0.85);
      naturalDeathOccurred = _random.nextDouble() < deathChance;
    }

    return AgingResult(
      character: character.copyWith(stats: stats),
      ageBand: band,
      deltas: deltas,
      naturalDeathOccurred: naturalDeathOccurred,
    );
  }
}
