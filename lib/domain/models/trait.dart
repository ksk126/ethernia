/// 특성 희귀도 등급.
enum TraitRarity {
  common(id: 'common', label: '일반'),
  rare(id: 'rare', label: '희귀'),
  epic(id: 'epic', label: '전설');

  const TraitRarity({required this.id, required this.label});

  final String id;
  final String label;

  static TraitRarity fromId(String id) {
    return TraitRarity.values.firstWhere(
      (rarity) => rarity.id == id,
      orElse: () => TraitRarity.common,
    );
  }
}

/// 캐릭터 무작위 특성 정의 (구상안 4.5).
///
/// 구체적인 수치 보정치는 밸런스 확정 전이므로 [effectTags]로 데이터 기반 분기 훅을 남긴다.
class CharacterTrait {
  CharacterTrait({
    required this.id,
    required this.name,
    required this.description,
    this.rarity = TraitRarity.common,
    List<String> effectTags = const [],
  }) : effectTags = List.unmodifiable(effectTags);

  factory CharacterTrait.fromJson(Map<String, dynamic> json) {
    final rawTags = json['effectTags'] as List<dynamic>? ?? const [];
    return CharacterTrait(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String,
      rarity: TraitRarity.fromId(json['rarity'] as String? ?? 'common'),
      effectTags: rawTags.map((tag) => tag.toString()).toList(),
    );
  }

  final String id;
  final String name;
  final String description;
  final TraitRarity rarity;
  final List<String> effectTags;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'rarity': rarity.id,
      'effectTags': effectTags,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CharacterTrait &&
        other.id == id &&
        other.name == name &&
        other.description == description &&
        other.rarity == rarity &&
        _listEquals(other.effectTags, effectTags);
  }

  @override
  int get hashCode =>
      Object.hash(id, name, description, rarity, Object.hashAll(effectTags));
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
