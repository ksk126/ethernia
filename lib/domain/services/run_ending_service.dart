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
  });

  final Character character;
  final AccountProgress account;
  final bool archived;
  final String summaryNarrative;
  final String? endingTitle;
  final int currencyEarned;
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

  RunEndingResult finalizeRun({
    required Character character,
    required AccountProgress account,
    required RunStatus finalStatus,
    EndingDefinition? ending,
    Race? race,
    CharacterClass? characterClass,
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
      if (ending != null) {
        unlockedEndings.add(ending.endingId);
      }
      updatedAccount = account.copyWith(
        archive: archive,
        unlockedEndings: unlockedEndings,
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
    );
  }

  String _buildSummaryNarrative({
    required Character character,
    required RunStatus finalStatus,
    required EndingDefinition? ending,
    required String raceName,
    required String className,
    required int yearsLived,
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

    return '${character.name}은(는) $raceName $className로서 '
        '${GameConfig.startingAge}세에 시작한 여정을 ${character.age}세에 마쳤다. '
        '그의 짧은 삶이 남긴 기억과 도감 단서는 다음 인연으로 이어진다.';
  }
}
