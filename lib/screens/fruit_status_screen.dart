import 'dart:math' as math;
import 'package:buggie/widgets/character_animation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/fruit.dart';

class FruitStatusScreen extends StatelessWidget {
  final Fruit fruit;

  const FruitStatusScreen({
    super.key,
    required this.fruit,
  });

  static const double designWidth = 402;
  static const double designHeight = 850;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        // 위쪽 상태바
        statusBarColor: Color(0xFF29AEEF),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,

        // 아래쪽 안드로이드 내비게이션 바
        // 베이지색 바닥과 이어지도록 설정
        systemNavigationBarColor: Color(0xFFF7DEC8),
        systemNavigationBarDividerColor: Color(0xFFF6DBC5),
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        // 화면 아래에 남는 공간도 베이지색
        backgroundColor: const Color(0xFF29AEEF),
        body: SafeArea(
          // 하단 시스템 영역까지 직접 베이지색으로 채우기 위해 false
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double scale = math.min(
                constraints.maxWidth / designWidth,
                constraints.maxHeight / designHeight,
              );

              final double sceneWidth = designWidth * scale;
              final double sceneHeight = designHeight * scale;

              return Column(
                children: [
                  // 실제 피그마 화면
                  Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: sceneWidth,
                      height: sceneHeight,
                      child: Transform.scale(
                        scale: scale,
                        alignment: Alignment.topLeft,
                        child: const SizedBox(
                          width: designWidth,
                          height: designHeight,
                          child: _HealthyScene(),
                        ),
                      ),
                    ),
                  ),

                  // 화면 비율 때문에 아래에 남는 공간
                  // 파란색이 아니라 바닥과 동일한 베이지색으로 채움
                  const Expanded(
                    child: ColoredBox(
                      color: Color(0xFFF6DBC5),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _HealthyScene extends StatelessWidget {
  const _HealthyScene();

  static const String statusPath = 'assets/images/status';

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        // 전체 바탕색
        const Positioned.fill(
          child: ColoredBox(
            color: Color(0xFF69C4F1),
          ),
        ),

        // 초록색 땅
        const Positioned(
          left: 0,
          right: 0,
          top: 498,
          bottom: 74,
          child: ColoredBox(
            color: Color(0xFF08C94C),
          ),
        ),

        // 왼쪽 큰 구름
        Positioned(
          left: 8,
          top: 162,
          width: 127,
          height: 73,
          child: CharacterAnimation(
            type: MotionType.slowCloud,
            child: Image.asset(
              '$statusPath/healthy_left_big_cloud.png',
              fit: BoxFit.contain,
            ),
          ),
        ),

// 왼쪽 작은 구름
        Positioned(
          left: 89,
          top: 130,
          width: 74,
          height: 38,
          child: CharacterAnimation(
            type: MotionType.slowCloud,
            child: Image.asset(
              '$statusPath/healthy_left_small_cloud.png',
              fit: BoxFit.contain,
            ),
          ),
        ),

// 오른쪽 구름
        Positioned(
          left: 262,
          top: 128,
          width: 130,
          height: 73,
          child: CharacterAnimation(
            type: MotionType.slowCloud,
            child: Image.asset(
              '$statusPath/healthy_right_cloud.png',
              fit: BoxFit.contain,
            ),
          ),
        ),

        // 해
        Positioned(
          left: 269,
          top: 145,
          width: 123,
          height: 123,
          child: CharacterAnimation(
            type: MotionType.sun,
            child: Image.asset(
              '$statusPath/healthy_sun.png',
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),

        // 사과
        // 나중에 상태가 바뀌면 이 이미지만 교체
        Positioned(
          left: 39,
          top: 189,
          width: 331,
          height: 372,
          child: Image.asset(
            '$statusPath/healthy_apple.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),

        // 노란색 돗자리
        Positioned(
          left: 0,
          top: 559,
          width: 402,
          height: 181,
          child: Image.asset(
            '$statusPath/healthy_yellow_carpet.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),

        // 아래쪽 잔디
        Positioned(
          left: 0,
          top: 733,
          width: 398,
          height: 46,
          child: Image.asset(
            '$statusPath/healthy_grass.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),

        // 고양이
        Positioned(
          left: 0,
          top: 349,
          width: 211,
          height: 257,
          child: CharacterAnimation(
            type: MotionType.healthyCat,
            child: Image.asset(
              '$statusPath/healthy_cat.png',
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),

        // 애벌레
        Positioned(
          left: 78,
          top: 505,
          width: 258,
          height: 173,
          child: CharacterAnimation(
            type: MotionType.healthyBug,
            child: Image.asset(
              '$statusPath/healthy_bug.png',
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),

        // 오른쪽 꽃
        Positioned(
          left: 343,
          top: 506,
          width: 42,
          height: 77,
          child: Image.asset(
            '$statusPath/healthy_flower2.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),

        // 왼쪽 꽃
        Positioned(
          left: 9,
          top: 653,
          width: 42,
          height: 77,
          child: Image.asset(
            '$statusPath/healthy_flower1.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),

        // 바구니
        Positioned(
          left: 221,
          top: 610,
          width: 149,
          height: 129,
          child: Image.asset(
            '$statusPath/healthy_basket.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),

        // 베이지색 바닥
        // 화면 맨 아래까지 표시
        // 바닥 이미지의 투명한 부분에서 파란색이 비치지 않도록 하는 배경
        const Positioned(
          left: 0,
          right: 0,
          top: 776,
          bottom: 0,
          child: ColoredBox(
            color: Color(0xFFF6DBC5),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 776,
          bottom: 0,
          child: Image.asset(
            '$statusPath/healthy_underbar.png',
            fit: BoxFit.fill,
            filterQuality: FilterQuality.high,
          ),
        ),

        // 상단 파란색 헤더
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 56,
          child: ColoredBox(
            color: Color(0xFF29AEEF),
          ),
        ),

        // 실제 BUGGIE 로고
        Positioned(
          top: 12,
          left: 146,
          width: 110,
          height: 32,
          child: Image.asset(
            '$statusPath/buggie.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),

        // 메뉴 버튼
        const Positioned(
          top: 14,
          right: 14,
          width: 30,
          height: 30,
          child: Icon(
            Icons.menu,
            color: Colors.white,
            size: 29,
          ),
        ),

        // 오염도 바
        Positioned(
          top: 65,
          left: 40,
          width: 321,
          height: 46,
          child: Image.asset(
            '$statusPath/healthy_bar.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),
      ],
    );
  }
}