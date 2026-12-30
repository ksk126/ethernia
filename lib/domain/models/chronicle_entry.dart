/// 한 캐릭터의 개인 연대기 기록 항목 (구상안 15.4).
class ChronicleEntry {
  const ChronicleEntry({
    required this.age,
    required this.eventId,
    required this.narrativeText,
    required this.timestamp,
    this.choiceId,
    this.outcomeId,
  });

  factory ChronicleEntry.fromJson(Map<String, dynamic> json) {
    return ChronicleEntry(
      age: json['age'] as int,
      eventId: json['eventId'] as String,
      choiceId: json['choiceId'] as String?,
      outcomeId: json['outcomeId'] as String?,
      narrativeText: json['narrativeText'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
    );
  }

  final int age;
  final String eventId;
  final String? choiceId;
  final String? outcomeId;
  final String narrativeText;
  final DateTime timestamp;

  Map<String, dynamic> toJson() {
    return {
      'age': age,
      'eventId': eventId,
      'choiceId': choiceId,
      'outcomeId': outcomeId,
      'narrativeText': narrativeText,
      'timestamp': timestamp.toUtc().toIso8601String(),
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChronicleEntry &&
        other.age == age &&
        other.eventId == eventId &&
        other.choiceId == choiceId &&
        other.outcomeId == outcomeId &&
        other.narrativeText == narrativeText &&
        other.timestamp.toUtc() == timestamp.toUtc();
  }

  @override
  int get hashCode => Object.hash(
    age,
    eventId,
    choiceId,
    outcomeId,
    narrativeText,
    timestamp.toUtc(),
  );
}
