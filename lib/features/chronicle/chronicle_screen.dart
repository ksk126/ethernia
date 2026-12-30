import 'package:flutter/material.dart';

import '../../data/repositories/local/local_save_repository.dart';
import '../../domain/models/character.dart';
import '../../domain/models/chronicle_entry.dart';

/// 개인 연대기 조회 화면 (구상안 14.2, #38).
class ChronicleScreen extends StatefulWidget {
  const ChronicleScreen({super.key, this.saveRepository});

  final SaveRepository? saveRepository;

  @override
  State<ChronicleScreen> createState() => _ChronicleScreenState();
}

class _ChronicleScreenState extends State<ChronicleScreen> {
  late final SaveRepository _saveRepository;
  Character? _character;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _saveRepository = widget.saveRepository ?? LocalSaveRepository();
    _load();
  }

  Future<void> _load() async {
    final character = await _saveRepository.loadCurrentCharacter();
    if (!mounted) return;
    setState(() {
      _character = character;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final character = _character;
    final entries = character == null
        ? const <ChronicleEntry>[]
        : character.chronicle.reversed.toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(character == null ? '연대기' : '${character.name}의 연대기'),
      ),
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
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : entries.isEmpty
            ? const Center(
                child: Text(
                  '아직 기록된 연대기가 없습니다.',
                  style: TextStyle(color: Color(0xFFB9B2A5)),
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: entries.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF171A27),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF282218),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: const Color(0xFF8C7242),
                                ),
                              ),
                              child: Text(
                                '${entry.age}세',
                                style: const TextStyle(
                                  color: Color(0xFFB99B61),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                entry.narrativeText,
                                style: const TextStyle(
                                  color: Color(0xFFE8DCC3),
                                  fontSize: 14,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
      ),
    );
  }
}
