import '../config/game_config.dart';

/// 자동 전투용 몬스터 정의 (구상안 9장, 17.2).
class MonsterDefinition {
  const MonsterDefinition({
    required this.id,
    required this.name,
    required this.description,
    required this.tier,
    required this.hp,
    required this.attack,
    required this.defense,
    required this.speed,
    required this.goldReward,
    required this.codexEntryId,
    this.lethalOnDefeat = false,
  });

  factory MonsterDefinition.fromJson(Map<String, dynamic> json) {
    return MonsterDefinition(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String,
      tier: json['tier'] as int? ?? 1,
      hp: (json['hp'] as num).toDouble(),
      attack: (json['attack'] as num).toDouble(),
      defense: (json['defense'] as num).toDouble(),
      speed: (json['speed'] as num).toDouble(),
      goldReward: json['gold_reward'] as int? ?? 10,
      codexEntryId: json['codex_entry_id'] as String? ?? 'monster_${json['id']}',
      lethalOnDefeat: json['lethal_on_defeat'] as bool? ?? false,
    );
  }

  final String id;
  final String name;
  final String description;
  final int tier;
  final double hp;
  final double attack;
  final double defense;
  final double speed;
  final int goldReward;
  final String codexEntryId;
  final bool lethalOnDefeat;

  /// 마왕의 힘 증대 설정에 따라 캐릭터 나이 기준 스케일 배율을 계산한다.
  static double ageScaleFactor(int characterAge) {
    final years = (characterAge - GameConfig.startingAge).clamp(0, 120);
    return 1.0 + years * GameConfig.monsterAnnualPowerScale;
  }

  /// 캐릭터 시기에 맞춰 강화된 몬스터 능력치를 반환한다.
  MonsterDefinition scaledForAge(int characterAge) {
    final factor = ageScaleFactor(characterAge);
    if ((factor - 1.0).abs() < 1e-9) return this;
    final speedFactor = 1.0 + (factor - 1.0) * 0.4;
    return MonsterDefinition(
      id: id,
      name: name,
      description: description,
      tier: tier,
      hp: (hp * factor).roundToDouble(),
      attack: (attack * factor).roundToDouble(),
      defense: (defense * factor).roundToDouble(),
      speed: (speed * speedFactor).roundToDouble(),
      goldReward: goldReward,
      codexEntryId: codexEntryId,
      lethalOnDefeat: lethalOnDefeat,
    );
  }
}
