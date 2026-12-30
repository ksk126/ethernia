/// 종족 정의.
///
/// 확정 규칙에 따라 종족별 능력치 보정치는 없으며,
/// 고유 이벤트·대화·선택지 분기를 위한 식별자와 서사 정보를 보관한다.
class Race {
  const Race({
    required this.id,
    required this.name,
    required this.description,
    required this.dialogueTag,
  });

  factory Race.fromJson(Map<String, dynamic> json) {
    return Race(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String,
      dialogueTag: json['dialogueTag'] as String? ?? json['id'] as String,
    );
  }

  final String id;
  final String name;
  final String description;
  final String dialogueTag;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'dialogueTag': dialogueTag,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Race &&
        other.id == id &&
        other.name == name &&
        other.description == description &&
        other.dialogueTag == dialogueTag;
  }

  @override
  int get hashCode => Object.hash(id, name, description, dialogueTag);
}
