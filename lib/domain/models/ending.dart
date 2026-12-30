/// 엔딩 정의 (구상안 11장, 17.2).
class EndingDefinition {
  const EndingDefinition({
    required this.endingId,
    required this.title,
    required this.description,
    required this.epilogueTemplate,
    this.allowArchive = true,
  });

  factory EndingDefinition.fromJson(Map<String, dynamic> json) {
    return EndingDefinition(
      endingId: json['ending_id'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      epilogueTemplate: json['epilogue_template'] as String,
      allowArchive: json['allow_archive'] as bool? ?? true,
    );
  }

  final String endingId;
  final String title;
  final String description;
  final String epilogueTemplate;
  final bool allowArchive;
}
