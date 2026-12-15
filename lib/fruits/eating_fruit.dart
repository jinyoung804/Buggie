import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/fruit.dart';
import 'fruit_config_map.dart';

class EatingFruit extends StatelessWidget {
  final Fruit fruit;
  final double pollution;

  const EatingFruit({
    super.key,
    required this.fruit,
    required this.pollution,
  });

  @override
  Widget build(BuildContext context) {
    final config = fruitConfigMap[fruit.id];

    final progress =
    (pollution / 100).clamp(0.0, 1.0).toDouble();

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;

        final left = config?.left ?? 39;
        final top = config?.top ?? 189;
        final width = config?.width ?? 331;
        final height = config?.height ?? 372;

        final imagePath =
            config?.healthyImage ?? fruit.imagePath;

        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: w * left / 402,
              top: h * top / 850,
              width: w * width / 402,
              height: h * height / 850,
              child: ClipPath(
                clipper: _FruitBiteClipper(
                  progress: progress,
                ),
                child: ColorFiltered(
                  colorFilter: ColorFilter.mode(
                    Color.fromARGB(
                      (progress * 45).round(),
                      105,
                      83,
                      35,
                    ),
                    BlendMode.srcATop,
                  ),
                  child: Image.asset(
                    imagePath,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// 오염도에 따라 갉아 먹힌 자국 생성
class _FruitBiteClipper extends CustomClipper<Path> {
  final double progress;

  const _FruitBiteClipper({
    required this.progress,
  });

  @override
  Path getClip(Size size) {
    Path fruitPath = Path()
      ..addRect(Offset.zero & size);

    final w = size.width;
    final h = size.height;

    final base = math.min(w, h);

    void bite({
      required double x,
      required double y,
      required double radius,
      required double start,
    }) {
      final amount = ((progress - start) /
          (1.0 - start))
          .clamp(0.0, 1.0)
          .toDouble();

      if (amount <= 0) return;

      final center = Offset(
        w * x,
        h * y,
      );

      final r = base * radius * amount;

      final bitePath = Path();

      // 가운데 갉아 먹힌 부분
      bitePath.addOval(
        Rect.fromCircle(
          center: center,
          radius: r * 0.78,
        ),
      );

      // 가장자리 울퉁불퉁한 자국
      for (int i = 0; i < 10; i++) {
        final angle = math.pi * 2 * i / 10;

        final offset = Offset(
          math.cos(angle) * r * 0.72,
          math.sin(angle) * r * 0.72,
        );

        bitePath.addOval(
          Rect.fromCircle(
            center: center + offset,
            radius: r * 0.29,
          ),
        );
      }

      fruitPath = Path.combine(
        PathOperation.difference,
        fruitPath,
        bitePath,
      );
    }

    // 왼쪽 위
    bite(
      x: 0.25,
      y: 0.34,
      radius: 0.17,
      start: 0.0,
    );

    // 오른쪽 가운데
    bite(
      x: 0.76,
      y: 0.50,
      radius: 0.16,
      start: 0.15,
    );

    // 위쪽 가장자리
    bite(
      x: 0.60,
      y: 0.15,
      radius: 0.15,
      start: 0.35,
    );

    // 왼쪽 아래
    bite(
      x: 0.29,
      y: 0.73,
      radius: 0.16,
      start: 0.55,
    );

    // 오른쪽 위
    bite(
      x: 0.86,
      y: 0.26,
      radius: 0.12,
      start: 0.75,
    );

    return fruitPath;
  }

  @override
  bool shouldReclip(
      covariant _FruitBiteClipper oldClipper,
      ) {
    return oldClipper.progress != progress;
  }
}