
import 'package:flutter/material.dart';

class TitleScreen extends StatelessWidget {
  const TitleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF252638),
              Color(0xFF10121B),
              Color(0xFF090A10),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),

              const Text(
                'ETERNIA',
                style: TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 8,
                  color: Color(0xFFE8DCC3),
                ),
              ),

              const SizedBox(height: 12),

              const Text(
                'CHRONICLES',
                style: TextStyle(
                  fontSize: 18,
                  letterSpacing: 6,
                  color: Color(0xFFB99B61),
                ),
              ),

              const SizedBox(height: 24),

              const Text(
                '영원의 세계에서, 새로운 이야기가 시작된다.',
                style: TextStyle(
                  fontSize: 14,
                  color: Color(0xFFB9B2A5),
                ),
              ),

              const Spacer(),

              SizedBox(
                width: 240,
                height: 52,
                child: ElevatedButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('캐릭터 생성 화면은 다음 단계에서 구현합니다.'),
                      ),
                    );
                  },
                  child: const Text(
                    '새로운 이야기 시작',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              const Text(
                'ETERNIA CHRONICLES',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white38,
                  letterSpacing: 2,
                ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
