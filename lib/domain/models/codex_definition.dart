import 'account_progress.dart';

/// 도감 카탈로그 메타 정의 (구상안 10.2, 10.3).
class CodexDefinition {
  CodexDefinition({
    required this.entryId,
    required this.category,
    required this.title,
    required Map<int, String> stages,
    this.unlockHint = '',
  }) : stages = Map.unmodifiable(stages);

  factory CodexDefinition.fromJson(Map<String, dynamic> json) {
    final rawStages = json['stages'] as Map<String, dynamic>? ?? const {};
    final parsedStages = <int, String>{};
    for (final entry in rawStages.entries) {
      final level = int.tryParse(entry.key);
      if (level != null) {
        parsedStages[level] = entry.value.toString();
      }
    }
    return CodexDefinition(
      entryId: json['entry_id'] as String,
      category: CodexCategory.fromId(json['category'] as String),
      title: json['title'] as String,
      stages: parsedStages,
      unlockHint: json['unlock_hint'] as String? ?? '',
    );
  }

  final String entryId;
  final CodexCategory category;
  final String title;
  final Map<int, String> stages;
  final String unlockHint;

  int get maxLevel => stages.keys.isEmpty
      ? 1
      : stages.keys.reduce((a, b) => a > b ? a : b);

  static String stageLabel(int level) {
    return switch (level) {
      1 => '발견',
      2 => '관찰',
      3 => '분석',
      _ => '심층 해금',
    };
  }
}
