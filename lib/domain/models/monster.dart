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
}
