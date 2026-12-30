/// 캐릭터의 5가지 기본 능력치 정의 (구상안 4.2).
enum StatType {
  strength(
    id: 'str',
    shortLabel: 'STR',
    label: '힘',
    description: '물리 공격, 무거운 무기, 힘을 이용한 장애물·위협 판정',
  ),
  vitality(
    id: 'vit',
    shortLabel: 'VIT',
    label: '체력',
    description: '최대 생명력, 방어, 질병·피로·생존 판정',
  ),
  dexterity(
    id: 'dex',
    shortLabel: 'DEX',
    label: '민첩',
    description: '명중, 회피, 행동 순서, 잠입·손재주 판정',
  ),
  intelligence(
    id: 'int',
    shortLabel: 'INT',
    label: '지능',
    description: '마법 공격, 마법 연구, 지식·분석 판정',
  ),
  wisdom(
    id: 'wis',
    shortLabel: 'WIS',
    label: '정신력',
    description: '정신 저항, 치유·신앙, 공포·유혹·의지 판정',
  );

  const StatType({
    required this.id,
    required this.shortLabel,
    required this.label,
    required this.description,
  });

  final String id;
  final String shortLabel;
  final String label;
  final String description;

  static StatType fromId(String id) {
    return StatType.values.firstWhere(
      (type) => type.id == id,
      orElse: () => throw ArgumentError.value(id, 'id', 'Unknown StatType id'),
    );
  }
}

/// 능력치 묶음.
///
/// 구상안 7.4 원칙에 따라 내부 계산값은 `double`(소수점)로 저장하고,
/// 화면 표시용 정수는 [getDisplayValue]로 반올림해 제공한다.
class Stats {
  const Stats({
    required this.strength,
    required this.vitality,
    required this.dexterity,
    required this.intelligence,
    required this.wisdom,
  });

  factory Stats.fromMap(Map<StatType, num> values) {
    return Stats(
      strength: (values[StatType.strength] ?? 0).toDouble(),
      vitality: (values[StatType.vitality] ?? 0).toDouble(),
      dexterity: (values[StatType.dexterity] ?? 0).toDouble(),
      intelligence: (values[StatType.intelligence] ?? 0).toDouble(),
      wisdom: (values[StatType.wisdom] ?? 0).toDouble(),
    );
  }

  factory Stats.fromJson(Map<String, dynamic> json) {
    double readNum(String key) {
      final value = json[key];
      if (value is num) {
        return value.toDouble();
      }
      throw FormatException('Invalid numeric value for stat "$key": $value');
    }

    return Stats(
      strength: readNum('strength'),
      vitality: readNum('vitality'),
      dexterity: readNum('dexterity'),
      intelligence: readNum('intelligence'),
      wisdom: readNum('wisdom'),
    );
  }

  final double strength;
  final double vitality;
  final double dexterity;
  final double intelligence;
  final double wisdom;

  double getValue(StatType type) {
    return switch (type) {
      StatType.strength => strength,
      StatType.vitality => vitality,
      StatType.dexterity => dexterity,
      StatType.intelligence => intelligence,
      StatType.wisdom => wisdom,
    };
  }

  int getDisplayValue(StatType type) => getValue(type).round();

  double get total => strength + vitality + dexterity + intelligence + wisdom;

  int get displayTotal =>
      StatType.values.fold(0, (sum, type) => sum + getDisplayValue(type));

  Stats withValue(StatType type, double value) {
    return switch (type) {
      StatType.strength => Stats(
        strength: value,
        vitality: vitality,
        dexterity: dexterity,
        intelligence: intelligence,
        wisdom: wisdom,
      ),
      StatType.vitality => Stats(
        strength: strength,
        vitality: value,
        dexterity: dexterity,
        intelligence: intelligence,
        wisdom: wisdom,
      ),
      StatType.dexterity => Stats(
        strength: strength,
        vitality: vitality,
        dexterity: value,
        intelligence: intelligence,
        wisdom: wisdom,
      ),
      StatType.intelligence => Stats(
        strength: strength,
        vitality: vitality,
        dexterity: dexterity,
        intelligence: value,
        wisdom: wisdom,
      ),
      StatType.wisdom => Stats(
        strength: strength,
        vitality: vitality,
        dexterity: dexterity,
        intelligence: intelligence,
        wisdom: value,
      ),
    };
  }

  Stats addDelta(StatType type, double delta) {
    return withValue(type, getValue(type) + delta);
  }

  /// 후보 능력치 중복 여부를 비교하기 위한 정수 분배 키.
  String toDistributionKey() {
    return StatType.values.map((type) => getDisplayValue(type)).join('-');
  }

  Map<String, dynamic> toJson() {
    return {
      'strength': strength,
      'vitality': vitality,
      'dexterity': dexterity,
      'intelligence': intelligence,
      'wisdom': wisdom,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Stats &&
        other.strength == strength &&
        other.vitality == vitality &&
        other.dexterity == dexterity &&
        other.intelligence == intelligence &&
        other.wisdom == wisdom;
  }

  @override
  int get hashCode => Object.hash(
    strength,
    vitality,
    dexterity,
    intelligence,
    wisdom,
  );

  @override
  String toString() {
    return 'Stats(STR: $strength, VIT: $vitality, DEX: $dexterity, INT: $intelligence, WIS: $wisdom)';
  }
}
