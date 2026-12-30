import '../models/account_progress.dart';
import '../models/character.dart';
import '../models/codex_definition.dart';

/// 계정 단위 도감 해금·단계 상승 서비스 (구상안 10장).
class CodexService {
  const CodexService();

  /// 지정된 도감 항목을 해금하거나 단계를 올린다.
  ///
  /// 이미 더 높은 단계로 해금된 경우 단계를 낮추지 않는다.
  AccountProgress unlockOrAdvance({
    required AccountProgress account,
    required String entryId,
    required CodexCategory category,
    required Character discoverer,
    required String historyNote,
    bool advanceIfUnlocked = false,
    CodexDefinition? definition,
  }) {
    final codex = Map<String, CodexEntry>.from(account.codex);
    final flags = Set<String>.from(account.unlockedStoryFlags);
    final existing = codex[entryId];
    final maxLevel = definition?.maxLevel ?? 4;

    if (existing == null) {
      codex[entryId] = CodexEntry(
        entryId: entryId,
        category: category,
        discoveredLevel: 1,
        firstDiscoveredBy: discoverer.name,
        discoveryHistory: [historyNote],
      );
    } else {
      final nextLevel = advanceIfUnlocked
          ? (existing.discoveredLevel + 1).clamp(1, maxLevel)
          : existing.discoveredLevel;
      final history = List<String>.from(existing.discoveryHistory);
      if (!history.contains(historyNote)) {
        history.add(historyNote);
      }
      codex[entryId] = CodexEntry(
        entryId: entryId,
        category: existing.category,
        discoveredLevel: nextLevel,
        firstDiscoveredBy: existing.firstDiscoveredBy ?? discoverer.name,
        discoveryHistory: history,
      );
    }

    flags.add('codex_$entryId');
    return account.copyWith(codex: codex, unlockedStoryFlags: flags);
  }
}
