import 'package:flutter/material.dart';

import 'battle_sprite_registry.dart';

/// 도트 스프라이트 슬롯 위젯.
///
/// 현재는 [BattleSpriteSpec.pixelGrid]로 레트로 도트 형태를 렌더링하고,
/// 추후 `useAssetImage: true`로 전환하면 [Image.asset] PNG 도트를
/// `FilterQuality.none`으로 선명하게 표시한다 (파일 누락 시 자동 폴백).
class BattleSpriteWidget extends StatelessWidget {
  const BattleSpriteWidget({
    super.key,
    required this.spec,
    this.size = 76,
    this.flipHorizontal = false,
  });

  final BattleSpriteSpec spec;
  final double size;
  final bool flipHorizontal;

  @override
  Widget build(BuildContext context) {
    final fallback = _PixelGridWidget(spec: spec, size: size);
    final sprite = spec.useAssetImage
        ? Image.asset(
            spec.assetPath,
            width: size,
            height: size,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.none,
            errorBuilder: (context, error, stackTrace) => fallback,
          )
        : fallback;

    if (!flipHorizontal) return sprite;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.diagonal3Values(-1, 1, 1),
      child: sprite,
    );
  }
}

class _PixelGridWidget extends StatelessWidget {
  const _PixelGridWidget({required this.spec, required this.size});

  final BattleSpriteSpec spec;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _PixelGridPainter(spec: spec),
    );
  }
}

class _PixelGridPainter extends CustomPainter {
  const _PixelGridPainter({required this.spec});

  final BattleSpriteSpec spec;

  @override
  void paint(Canvas canvas, Size size) {
    final rows = spec.pixelGrid.length;
    if (rows == 0) return;
    final cols = spec.pixelGrid.first.length;
    if (cols == 0) return;

    final cellW = size.width / cols;
    final cellH = size.height / rows;
    final paint = Paint()..isAntiAlias = false;

    for (var y = 0; y < rows; y++) {
      final row = spec.pixelGrid[y];
      for (var x = 0; x < row.length; x++) {
        final token = row[x];
        final color = spec.palette[token];
        if (color == null) continue;
        paint.color = color;
        canvas.drawRect(
          Rect.fromLTWH(x * cellW, y * cellH, cellW + 0.5, cellH + 0.5),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PixelGridPainter oldDelegate) {
    return oldDelegate.spec != spec;
  }
}
