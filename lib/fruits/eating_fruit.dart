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

  static const String path = 'assets/images/status';

  @override
  Widget build(BuildContext context) {
    final config = fruitConfigMap[fruit.id];

    final isApple = fruit.id == 'apple';
    final isBlueberry = fruit.id == 'blueberry';

    // =========================
    // 과일별 위치 및 크기 설정
    // =========================

    final double left = isBlueberry
        ? 16
        : isApple
        ? 22
        : (config?.left ?? 22);

    final double top = isBlueberry
        ? 195
        : isApple
        ? 235
        : (config?.top ?? 235);

    final double width = isBlueberry
        ? 370
        : isApple
        ? 346
        : (config?.width ?? 346);

    final double height = isBlueberry
        ? 390
        : isApple
        ? 375
        : (config?.height ?? 375);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;

        // =========================
        // 갉아 먹힌 자국 생성 함수
        // =========================

        Widget buildBite({
          required String imageName,
          required double x,
          required double y,
          required double size,
          required double start,
          required double end,
          double angle = 0,
        }) {
          // 오염도에 따라 자국이 커지는 비율
          final progress =
          ((pollution - start) / (end - start))
              .clamp(0.0, 1.0)
              .toDouble();

          // 자연스럽게 커지는 애니메이션
          final scale =
          Curves.easeInOut.transform(progress);

          // 과일 크기에 비례한 자국 크기
          final biteSize = width * size;

          return Positioned(
            left: w *
                (left + width * x - biteSize / 2) /
                402,
            top: h *
                (top + height * y - biteSize / 2) /
                850,
            width: w * biteSize / 402,
            height: h * biteSize / 850,
            child: Transform.rotate(
              angle: angle,
              child: Transform.scale(
                scale: scale,
                child: Image.asset(
                  '$path/$imageName.png',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
          );
        }

        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.hardEdge,
          children: [
            // =========================
            // 1. 선택한 과일 이미지
            // 과일 선택 화면 이미지 재사용
            // =========================

            Positioned(
              left: w * left / 402,
              top: h * top / 850,
              width: w * width / 402,
              height: h * height / 850,
              child: Image.asset(
                fruit.imagePath,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
            ),

            // =========================
            // 2. 첫 번째 자국
            // 오염도 26~40%
            // =========================

            buildBite(
              imageName: 'eating_bite1',
              x: isBlueberry ? 0.41 : 0.233,
              y: isBlueberry ? 0.37 : 0.38,
              size: isBlueberry ? 0.18 : 0.303,
              start: 26,
              end: 40,
            ),

            // =========================
            // 3. 두 번째 자국
            // 오염도 51~65%
            // =========================

            buildBite(
              imageName: 'eating_bite2',
              x: isBlueberry ? 0.78 : 0.821,
              y: isBlueberry ? 0.51 : 0.523,
              size: isBlueberry ? 0.16 : 0.237,
              start: 51,
              end: 65,
            ),

            // =========================
            // 4. 세 번째 자국
            // 오염도 60~95%
            // =========================

            buildBite(
              imageName: 'eating_bite2',
              x: isBlueberry ? 0.37 : 0.225,
              y: isBlueberry ? 0.64 : 0.64,
              size: isBlueberry ? 0.18 : 0.275,
              start: 60,
              end: 95,
              angle: 0.4,
            ),

            // =========================
            // 5. 네 번째 자국
            // 오염도 73~98%
            // =========================

            buildBite(
              imageName: 'eating_bite1',
              x: isBlueberry ? 0.54 : 0.673,
              y: isBlueberry ? 0.34 : 0.28,
              size: isBlueberry ? 0.13 : 0.217,
              start: 73,
              end: 98,
              angle: -0.5,
            ),

            // =========================
            // 6. 다섯 번째 자국
            // 오염도 86~100%
            // =========================

            buildBite(
              imageName: 'eating_bite1',
              x: isBlueberry ? 0.50 : 0.355,
              y: isBlueberry ? 0.70 : 0.507,
              size: isBlueberry ? 0.12 : 0.188,
              start: 86,
              end: 100,
              angle: 0.8,
            ),
          ],
        );
      },
    );
  }
}