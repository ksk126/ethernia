import '../config/game_config.dart';
import '../models/account_progress.dart';
import '../models/character.dart';
import '../models/codex_definition.dart';

/// 도감 해금/단계 상승 결과 및 완성 보상 정보.
class CodexUnlockOutcome {
  const CodexUnlockOutcome({
    required this.account,
    this.currencyEarned = 0,
    this.completedNow = false,
    this.maxLevel = 1,
  });

  final AccountProgress account;
  final int currencyEarned;
  final bool completedNow;
  final int maxLevel;
}

/// 계정 단위 도감 해금·단계 상승, 완성 보상 및 메타 진실 확장 서비스 (구상안 10장).
class CodexService {
  const CodexService();

  static const List<({int count, String flag, String label})> truthMilestones = [
    (count: 5, flag: 'meta_truth_level_1', label: '진실의 조각'),
    (count: 10, flag: 'meta_truth_level_2', label: '감춰진 역사'),
    (count: 16, flag: 'meta_truth_level_3', label: '천공의 진실'),
    (count: 24, flag: 'meta_truth_level_4', label: '에테르니아의 기록'),
  ];

  /// 지정된 도감 항목을 해금하거나 단계를 올린다.
  ///
  /// 모든 단계(1~maxLevel)를 채운 시점에 1회만 소량의 환생 재화 보상을 지급한다.
  AccountProgress unlockOrAdvance({
    required AccountProgress account,
    required String entryId,
    required CodexCategory category,
    required Character discoverer,
    required String historyNote,
    bool advanceIfUnlocked = false,
    CodexDefinition? definition,
  }) {
    return unlockOrAdvanceWithReward(
      account: account,
      entryId: entryId,
      category: category,
      discoverer: discoverer,
      historyNote: historyNote,
      advanceIfUnlocked: advanceIfUnlocked,
      definition: definition,
    ).account;
  }

  /// 도감 해금/단계 상승과 함께 완성 보상 지급 여부를 함께 반환한다.
  CodexUnlockOutcome unlockOrAdvanceWithReward({
    required AccountProgress account,
    required String entryId,
    required CodexCategory category,
    required Character discoverer,
    required String historyNote,
    bool advanceIfUnlocked = false,
    CodexDefinition? definition,
  }) {
    final codex = Map<String, CodexEntry>.from(account.codex);
    final rewarded = Set<String>.from(account.rewardedCodexIds);
    final flags = Set<String>.from(account.unlockedStoryFlags);
    final existing = codex[entryId];
    final maxLevel = definition?.maxLevel ?? 4;

    final int nextLevel;
    if (existing == null) {
      nextLevel = 1;
      codex[entryId] = CodexEntry(
        entryId: entryId,
        category: category,
        discoveredLevel: nextLevel,
        firstDiscoveredBy: discoverer.name,
        discoveryHistory: [historyNote],
      );
    } else {
      nextLevel = advanceIfUnlocked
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

    var earned = 0;
    var completedNow = false;
    if (nextLevel >= maxLevel && !rewarded.contains(entryId)) {
      rewarded.add(entryId);
      earned = GameConfig.codexCompletionReward(maxLevel);
      completedNow = true;
    }

    flags.add('codex_$entryId');
    _syncMetaTruthFlags(codex, flags);
    return CodexUnlockOutcome(
      account: account.copyWith(
        codex: codex,
        rewardedCodexIds: rewarded,
        unlockedStoryFlags: flags,
        reincarnationCurrency: account.reincarnationCurrency + earned,
      ),
      currencyEarned: earned,
      completedNow: completedNow,
      maxLevel: maxLevel,
    );
  }

  /// 도감 화면에 표시할 다음 진실 확장 안내 문구를 생성한다.
  static String nextTruthMilestoneHint(AccountProgress account) {
    final total = account.codex.length;
    for (final milestone in truthMilestones) {
      if (total < milestone.count) {
        final remaining = milestone.count - total;
        return '다음 진실 확장 "${milestone.label}"까지 도감 $remaining건 (현재 $total/${milestone.count})';
      }
    }
    return '모든 진실 확장 단계 달성! 특수 메타 엔딩 조건이 열렸습니다.';
  }

  /// 현재 달성한 메타 진실 단계(0~4)를 반환한다.
  static int currentTruthLevel(AccountProgress account) {
    var level = 0;
    for (final milestone in truthMilestones) {
      if (account.codex.length >= milestone.count) {
        level++;
      }
    }
    return level;
  }

  static void _syncMetaTruthFlags(
    Map<String, CodexEntry> codex,
    Set<String> flags,
  ) {
    final total = codex.length;
    for (final milestone in truthMilestones) {
      if (total >= milestone.count) {
        flags.add(milestone.flag);
      }
    }

    final historyCount = codex.values
        .where((e) => e.category == CodexCategory.history)
        .length;
    final secretCount = codex.values
        .where((e) => e.category == CodexCategory.secret)
        .length;
    final regionCount = codex.values
        .where((e) => e.category == CodexCategory.region)
        .length;

    if (historyCount >= 2) flags.add('meta_truth_history_2');
    if (historyCount >= 4) flags.add('meta_truth_history_4');
    if (secretCount >= 2) flags.add('meta_truth_secret_2');
    if (secretCount >= 4) flags.add('meta_truth_secret_4');
    if (regionCount >= 3) flags.add('meta_truth_region_3');
  }
}
