import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/repositories/local/local_save_repository.dart';
import '../../domain/models/account_progress.dart';
import '../../domain/services/reincarnation_service.dart';
import '../../domain/services/reincarnation_shop_service.dart';

/// 설정 및 로컬 저장 백업(JSON 내보내기/가져오기) 화면 (구상안 14.2, 16.3).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.saveRepository});

  final SaveRepository? saveRepository;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final SaveRepository _saveRepository;
  AccountProgress? _account;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _saveRepository = widget.saveRepository ?? LocalSaveRepository();
    _load();
  }

  Future<void> _load() async {
    final account = await _saveRepository.loadAccountProgress();
    if (!mounted) return;
    setState(() {
      _account = account;
      _loading = false;
    });
  }

  Future<void> _toggleSkipTutorial(bool value) async {
    final account = _account;
    if (account == null) return;
    final updated = account.copyWith(
      settings: account.settings.copyWith(skipAcademyTutorial: value),
    );
    await _saveRepository.saveAccountProgress(updated);
    if (!mounted) return;
    setState(() => _account = updated);
  }

  Future<void> _exportJson() async {
    final exported = await _saveRepository.exportSaveJson();
    await Clipboard.setData(ClipboardData(text: exported));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('저장 데이터 JSON을 클립보드에 복사했습니다.')),
    );
  }

  Future<void> _showImportDialog() async {
    final controller = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF191C2B),
        title: const Text('저장 데이터 가져오기'),
        content: TextField(
          controller: controller,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: '내보낸 JSON 문자열을 붙여넣으세요',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('복원'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (raw == null || raw.isEmpty || !mounted) return;

    final ok = await _saveRepository.importSaveJson(raw);
    if (!mounted) return;
    if (ok) {
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('저장 데이터를 성공적으로 복원했습니다.')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('올바르지 않거나 호환되지 않는 저장 데이터입니다.')),
      );
    }
  }

  Future<void> _confirmResetAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF191C2B),
        title: const Text('모든 저장 데이터를 초기화할까요?'),
        content: const Text(
          '현재 캐릭터, 도감, 보관함, 환생 재화가 모두 삭제되며 복구할 수 없습니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('초기화'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _saveRepository.clearAll();
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('모든 저장 데이터를 초기화했습니다.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = _account;

    return Scaffold(
      appBar: AppBar(title: const Text('설정')),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF1A1D2D),
              Color(0xFF10121B),
              Color(0xFF0A0C12),
            ],
          ),
        ),
        child: _loading || account == null
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Material(
                        color: const Color(0xFF171A27),
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: Colors.white12),
                        ),
                        child: SwitchListTile(
                          title: const Text(
                            '아카데미 프롤로그 기본 스킵',
                            style: TextStyle(color: Color(0xFFE8DCC3)),
                          ),
                          subtitle: const Text(
                            '활성화해도 언제든 프롤로그 화면에서 스킵/진행을 고를 수 있습니다.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFFB9B2A5),
                            ),
                          ),
                          value: account.settings.skipAcademyTutorial,
                          onChanged: _toggleSkipTutorial,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF171A27),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '계정 현황',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFB99B61),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text('누적 플레이 횟수: ${account.totalRuns}회'),
                            Text('달성 엔딩: ${account.unlockedEndings.length}종'),
                            Text('보관함 캐릭터: ${account.archive.length}명'),
                            Text('도감 발견 항목: ${account.codex.length}건'),
                            Text('보유 환생 재화: ${account.reincarnationCurrency}'),
                            Text(
                              '환생 누적 강화: ${const ReincarnationService().describePermanentBonuses(account)}',
                            ),
                            Text(
                              '해금된 특성 등급: ${const ReincarnationShopService().describeUnlockedRarities(account)}',
                            ),
                            Text(
                              '상점 강화: ${const ReincarnationShopService().describeAppliedUpgrades(account)}',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: _exportJson,
                        icon: const Icon(Icons.copy_all_outlined),
                        label: const Text('저장 데이터 내보내기 (JSON 복사)'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _showImportDialog,
                        icon: const Icon(Icons.download_outlined),
                        label: const Text('저장 데이터 가져오기 (JSON 붙여넣기)'),
                      ),
                      const SizedBox(height: 20),
                      OutlinedButton.icon(
                        onPressed: _confirmResetAll,
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.redAccent,
                        ),
                        label: const Text(
                          '전체 데이터 초기화',
                          style: TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
