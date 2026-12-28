/// 직업 정의 (구상안 4.5, 8장).
class CharacterClass {
  const CharacterClass({
    required this.id,
    required this.name,
    required this.description,
    required this.roleSummary,
    this.isBaseClass = true,
  });

  factory CharacterClass.fromJson(Map<String, dynamic> json) {
    return CharacterClass(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String,
      roleSummary: json['roleSummary'] as String? ?? '',
      isBaseClass: json['isBaseClass'] as bool? ?? true,
    );
  }

  final String id;
  final String name;
  final String description;
  final String roleSummary;
  final bool isBaseClass;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'roleSummary': roleSummary,
      'isBaseClass': isBaseClass,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CharacterClass &&
        other.id == id &&
        other.name == name &&
        other.description == description &&
        other.roleSummary == roleSummary &&
        other.isBaseClass == isBaseClass;
  }

  @override
  int get hashCode =>
      Object.hash(id, name, description, roleSummary, isBaseClass);
}
