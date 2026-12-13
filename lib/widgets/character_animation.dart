import 'dart:math' as math;
import 'package:flutter/material.dart';

enum MotionType {
  healthyCat,
  healthyBug,
  sun,
  slowCloud,
  fastCloud,
  eatingBug,
  crawlingBug,
}

class CharacterAnimation extends StatefulWidget {
  final Widget child;
  final MotionType type;

  const CharacterAnimation({
    super.key,
    required this.child,
    required this.type,
  });

  @override
  State<CharacterAnimation> createState() =>
      _CharacterAnimationState();
}

class _CharacterAnimationState
    extends State<CharacterAnimation>
    with SingleTickerProviderStateMixin {

  late final AnimationController controller;

  @override
  void initState() {
    super.initState();

    controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      child: widget.child,
      builder: (context, child) {
        final t = controller.value * 2 * math.pi;

        double dx = 0;
        double dy = 0;
        double angle = 0;
        double scaleX = 1;
        double scaleY = 1;

        Alignment alignment = Alignment.center;

        switch (widget.type) {

        // 1단계 고양이 : 편안하게 호흡
          case MotionType.healthyCat:
            scaleY = 1 + math.sin(t * 6) * 0.018;
            scaleX = 1 - math.sin(t * 6) * 0.008;
            alignment = Alignment.bottomCenter;
            break;

        // 1단계 애벌레 : 누워서 꼬물꼬물
          case MotionType.healthyBug:
            dy = math.sin(t * 6) * 2;
            angle = math.sin(t * 6) * 0.035;
            scaleX = 1 + math.sin(t * 6) * 0.035;
            scaleY = 1 - math.sin(t * 6) * 0.025;
            alignment = Alignment.bottomCenter;
            break;

        // 1단계 해 : 천천히 회전
          case MotionType.sun:
            angle = t;
            scaleX = 1 + math.sin(t * 6) * 0.035;
            scaleY = scaleX;
            break;

        // 1단계 구름 : 느리게 이동
          case MotionType.slowCloud:
            dx = math.sin(t * 2) * 8;
            break;

        // 2단계 구름 : 조금 빠르게 이동
          case MotionType.fastCloud:
            dx = math.sin(t * 3) * 10;
            break;

        // 2단계 사과 위 애벌레 : 갉아 먹기
          case MotionType.eatingBug:
            dy = math.sin(t * 20) * 3;
            angle = math.sin(t * 20) * 0.075;
            scaleX = 1 + math.sin(t * 20) * 0.025;
            scaleY = 1 - math.sin(t * 20) * 0.05;
            alignment = Alignment.bottomCenter;
            break;

        // 2단계 바닥 애벌레 : 기어 다니기
          case MotionType.crawlingBug:
            dx = math.sin(t * 3) * 13;
            dy = math.sin(t * 12) * 2;
            scaleX = 1 + math.sin(t * 12) * 0.08;
            scaleY = 1 - math.sin(t * 12) * 0.06;
            angle = math.sin(t * 6) * 0.035;
            alignment = Alignment.bottomCenter;
            break;
        }

        return Transform.translate(
          offset: Offset(dx, dy),
          child: Transform.rotate(
            angle: angle,
            alignment: alignment,
            child: Transform.scale(
              scaleX: scaleX,
              scaleY: scaleY,
              alignment: alignment,
              child: child,
            ),
          ),
        );
      },
    );
  }
}