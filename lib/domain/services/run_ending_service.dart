import '../config/game_config.dart';
import '../models/account_progress.dart';
import '../models/character.dart';
import '../models/character_class.dart';
import '../models/chronicle_entry.dart';
import '../models/ending.dart';
import '../models/race.dart';
import 'reincarnation_service.dart';

/// 인생 종료 처리 결과 (엔딩·사망·은퇴 및 보관함 등록 여부·환생 재화 보상 포함).
class RunEndingResult {
  const RunEndingResult({
    required this.character,
    required this.account,
    required this.archived,
    required this.summaryNarrative,
    this.endingTitle,
    this.currencyEarned = 0,
    this.codexCurrencyEarned = 0,
  });

  final Character character;
  final AccountProgress account;
  final bool archived;
  final String summaryNarrative;
  final String? endingTitle;
  final int currencyEarned;
  final int codexCurrencyEarned;
}

/// 사망·은퇴·엔딩 처리와 보관함 등록 규칙을 담당하는 서비스 (구상안 11장, 12장).
///
/// 확정 규칙:
/// - 엔딩 달성 캐릭터만 일반 보관함에 등록한다.
/// - 사망·은퇴는 기본 보관함에 등록하지 않는다.
/// - 종료 유형별 환생 재화와 다음 인생 1회용 수석 졸업 특전 여부를 갱신한다.
class RunEndingService {
  const RunEndingService({
    this._reincarnationService = const ReincarnationService(),
  });

  final ReincarnationService _reincarnationService;

  static const Set<String> _excludedEventIds = {
    'academy_admission',
    'academy_prologue',
    'academy_prologue_skip',
    'run_died',
    'run_retired',
  };

  static const Map<String, String> _defaultNpcNames = {
    'npc_librarian': '왕립 대도서관 사서',
    'npc_rival': '아카데미의 동기',
    'npc_leonhardt': '레온하르트 베르너',
    'npc_elena': '엘레나 폰 아르벨',
    'npc_aiden': '에이든 실바레인',
    'npc_miria': '미리아',
    'npc_kyle': '카일 로젠베르크',
    'npc_seria': '세리아 교수',
    'npc_garen': '가렌 교관',
    'npc_bellos': '떠돌이 상인 벨로스',
    'npc_aria': '베테랑 모험가 아리아',
    'npc_serena': '제2왕녀 세레나 에르데인',
    'npc_aelia': '엘프 장로 아엘리아',
  };

  RunEndingResult finalizeRun({
    required Character character,
    required AccountProgress account,
    required RunStatus finalStatus,
    EndingDefinition? ending,
    Race? race,
    CharacterClass? characterClass,
    Map<String, String> relationshipNameMap = const {},
    String? customChronicleLine,
    DateTime? timestamp,
  }) {
    if (finalStatus == RunStatus.active) {
      throw ArgumentError.value(
        finalStatus,
        'finalStatus',
        'Final status cannot be active.',
      );
    }

    final now = timestamp ?? DateTime.now().toUtc();
    final raceName = race?.name ?? character.raceId;
    final className = characterClass?.name ?? character.classId;
    final yearsLived = (character.age - GameConfig.startingAge).clamp(0, 200);

    final summaryNarrative = _buildSummaryNarrative(
      character: character,
      finalStatus: finalStatus,
      ending: ending,
      raceName: raceName,
      className: className,
      yearsLived: yearsLived,
      relationshipNameMap: relationshipNameMap,
    );

    final closingEntry = ChronicleEntry(
      age: character.age,
      eventId: ending?.endingId ?? 'run_${finalStatus.id}',
      narrativeText: customChronicleLine ?? summaryNarrative,
      timestamp: now,
    );

    final finalizedCharacter = character.copyWith(
      runStatus: finalStatus,
      endingId: finalStatus == RunStatus.ended ? ending?.endingId : null,
      clearEndingId: finalStatus != RunStatus.ended,
      chronicle: [...character.chronicle, closingEntry],
    );

    final shouldArchive =
        finalStatus == RunStatus.ended && (ending?.allowArchive ?? true);

    var updatedAccount = account;
    if (shouldArchive) {
      final archive = List<Character>.from(account.archive)
        ..add(finalizedCharacter);
      final unlockedEndings = Set<String>.from(account.unlockedEndings);
      final unlockedFlags = Set<String>.from(account.unlockedStoryFlags);
      if (ending != null) {
        unlockedEndings.add(ending.endingId);
        // 전생 엔딩의 흔적(소문 이벤트 등)이 다음 인생에 남도록 메타 플래그 기록.
        unlockedFlags.add('legacy_ending_${ending.endingId}');
      }
      updatedAccount = account.copyWith(
        archive: archive,
        unlockedEndings: unlockedEndings,
        unlockedStoryFlags: unlockedFlags,
      );
    }

    final currencyEarned =
        _reincarnationService.currencyRewardForStatus(finalStatus);
    updatedAccount = _reincarnationService.grantPostRunRewards(
      account: updatedAccount,
      finishedCharacter: finalizedCharacter,
    );

    return RunEndingResult(
      character: finalizedCharacter,
      account: updatedAccount,
      archived: shouldArchive,
      summaryNarrative: summaryNarrative,
      endingTitle: ending?.title,
      currencyEarned: currencyEarned,
      codexCurrencyEarned: finalizedCharacter.codexCurrencyEarned,
    );
  }

  String _buildSummaryNarrative({
    required Character character,
    required RunStatus finalStatus,
    required EndingDefinition? ending,
    required String raceName,
    required String className,
    required int yearsLived,
    required Map<String, String> relationshipNameMap,
  }) {
    if (finalStatus == RunStatus.ended && ending != null) {
      return ending.epilogueTemplate
          .replaceAll('{name}', character.name)
          .replaceAll('{race}', raceName)
          .replaceAll('{class}', className)
          .replaceAll('{years}', '$yearsLived');
    }

    if (finalStatus == RunStatus.retired) {
      return '${character.name}은(는) $raceName $className로서 '
          '$yearsLived년간의 모험을 마치고 ${character.age}세에 조용히 은퇴했다. '
          '비록 거대한 엔딩에 도달하지는 못했으나, 그의 발자취는 개인 연대기에 남았다.';
    }

    return _buildDeathNarrative(
      character: character,
      raceName: raceName,
      className: className,
      relationshipNameMap: relationshipNameMap,
    );
  }

  String _buildDeathNarrative({
    required Character character,
    required String raceName,
    required String className,
    required Map<String, String> relationshipNameMap,
  }) {
    final buffer = StringBuffer()
      ..write(
        '${character.name}은 $raceName $className로서 '
        '${GameConfig.startingAge}세에 시작한 여정을 ${character.age}세에 마쳤다.',
      );

    // 해결한 주요 사건 연대기 기술 (최대 6건)
    final highlights = _selectDeathHighlights(character.chronicle);
    for (var i = 0; i < highlights.length; i++) {
      final entry = highlights[i];
      final sentence = _ensureTrailingPeriod(entry.narrativeText.trim());
      if (i == 0) {
        buffer.write(' 그는 ${entry.age}세에 $sentence');
      } else {
        buffer.write(' ${entry.age}세에 $sentence');
      }
    }

    // 사회관계 기술
    final positiveRelations =
        character.relationships.entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    if (positiveRelations.isNotEmpty) {
      final topNames = positiveRelations
          .take(3)
          .map(
            (e) =>
                relationshipNameMap[e.key] ?? _defaultNpcNames[e.key] ?? e.key,
          )
          .join(', ');
      final maxAffinity = positiveRelations.first.value;
      final bondWord = maxAffinity >= 4 ? '깊은 인연' : '소중한 인연';
      buffer.write(' 생전에 $topNames와(과) $bondWord을 맺었다.');
    } else {
      final useAlternative = character.id.hashCode.isEven;
      buffer.write(
        useAlternative
            ? ' 생전에 특별히 친한 사람은 없었다.'
            : ' 인간관계보다는 홀로 자신의 길에 집중한 삶이었다.',
      );
    }

    buffer.write(' 그의 삶이 남긴 기억과 도감 단서는 인연으로 이어진다.');
    return buffer.toString();
  }

  List<ChronicleEntry> _selectDeathHighlights(List<ChronicleEntry> chronicle) {
    final eligible = chronicle.where((entry) {
      if (_excludedEventIds.contains(entry.eventId)) return false;
      if (entry.outcomeId == 'expired') return false;
      return entry.narrativeText.trim().isNotEmpty;
    }).toList();

    const maxHighlights = 6;
    if (eligible.length <= maxHighlights) {
      return eligible;
    }

    // 긴 생애의 경우 첫 핵심 사건 + 고르게 분포한 주요 사건 + 마지막 사건 포함
    final selected = <ChronicleEntry>[];
    final step = (eligible.length - 1) / (maxHighlights - 1);
    for (var i = 0; i < maxHighlights; i++) {
      selected.add(eligible[(i * step).round()]);
    }
    return selected;
  }

  String _ensureTrailingPeriod(String text) {
    if (text.isEmpty) return text;
    if (text.endsWith('.') || text.endsWith('!') || text.endsWith('?')) {
      return text;
    }
    return '$text.';
  }
}
