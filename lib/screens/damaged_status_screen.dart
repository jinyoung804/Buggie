import 'dart:math' as math;
import 'quest_inventory_screen.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/fruit.dart';

class DamagedStatusScreen extends StatefulWidget {
  final Fruit fruit;

  const DamagedStatusScreen({
    super.key,
    required this.fruit,
  });

  @override
  State<DamagedStatusScreen> createState() =>
      _DamagedStatusScreenState();
}

class _DamagedStatusScreenState
    extends State<DamagedStatusScreen>
    with SingleTickerProviderStateMixin {

  static const String path = 'assets/images/status';

  late final AnimationController controller;

  @override
  void initState() {
    super.initState();

    controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFF29AEEF),
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: Color(0xFFBFB598),
        systemNavigationBarDividerColor: Color(0xFFBFB598),
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF29AEEF),
        body: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;

              // 일반 이미지 배치
              Widget image(
                  String name,
                  double x,
                  double y,
                  double width,
                  double height,
                  ) {
                return Positioned(
                  left: w * x / 402,
                  top: h * y / 850,
                  width: w * width / 402,
                  height: h * height / 850,
                  child: Image.asset(
                    '$path/$name.png',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                );
              }

              // 움직이는 캐릭터 이미지 배치
              Widget movingImage({
                required String name,
                required double x,
                required double y,
                required double width,
                required double height,
                required int type,
              }) {
                return Positioned(
                  left: w * x / 402,
                  top: h * y / 850,
                  width: w * width / 402,
                  height: h * height / 850,
                  child: AnimatedBuilder(
                    animation: controller,
                    child: Image.asset(
                      '$path/$name.png',
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                    ),
                    builder: (context, child) {
                      final t =
                          controller.value * 2 * math.pi;

                      double dx = 0;
                      double dy = 0;
                      double angle = 0;
                      double scaleX = 1;
                      double scaleY = 1;

                      switch (type) {
                      // 사과 위 초록 애벌레
                        case 1:
                          dy = math.sin(t * 8) * 4;
                          angle = math.sin(t * 8) * 0.08;
                          scaleY = 1 + math.sin(t * 8) * 0.04;
                          break;

                      // 분홍색 애벌레
                        case 2:
                          dx = math.sin(t * 2) * 14;
                          dy = math.sin(t * 8) * 2;
                          scaleX = 1 + math.sin(t * 8) * 0.06;
                          break;

                      // 작은 초록 애벌레
                        case 3:
                          dx = math.sin(t * 3) * 12;
                          dy = math.sin(t * 12) * 3;
                          scaleX = 1 + math.sin(t * 12) * 0.10;
                          scaleY = 1 - math.sin(t * 12) * 0.08;
                          angle = math.sin(t * 6) * 0.06;
                          break;

                      // 우산 쓴 고양이
                        case 4:
                          scaleY = 1 + math.sin(t * 3) * 0.012;
                          break;
                      }

                      return Transform.translate(
                        offset: Offset(
                          dx * w / 402,
                          dy * h / 850,
                        ),
                        child: Transform.rotate(
                          angle: angle,
                          alignment: Alignment.bottomCenter,
                          child: Transform.scale(
                            scaleX: scaleX,
                            scaleY: scaleY,
                            alignment: Alignment.bottomCenter,
                            child: child,
                          ),
                        ),
                      );
                    },
                  ),
                );
              }

              return Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  // =========================
                  // 1. 회색 하늘
                  // =========================

                  const Positioned.fill(
                    child: ColoredBox(
                      color: Color(0xFFD2D2D2),
                    ),
                  ),

                  // =========================
                  // 2. 초록색 땅
                  // =========================

                  Positioned(
                    top: h * 0.585,
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: const ColoredBox(
                      color: Color(0xFF16A84E),
                    ),
                  ),

                  // =========================
                  // 3. 구름
                  // =========================

                  image(
                    'eating_left_big_cloud',
                    -10, 165, 138, 77,
                  ),

                  image(
                    'eating_left_small_cloud',
                    80, 130, 80, 43,
                  ),

                  image(
                    'eating_right_cloud',
                    260, 130, 145, 80,
                  ),

                  image(
                    'eating_right_small_cloud',
                    255, 250, 115, 65,
                  ),

                  // =========================
                  // 4. 썩은 사과
                  // =========================

                  image(
                    'damaged_apple',
                    95, 470, 295, 130,
                  ),

                  // 사과 위 초록 애벌레
                  movingImage(
                    name: 'damaged_bug1',
                    x: 205,
                    y: 405,
                    width: 170,
                    height: 125,
                    type: 1,
                  ),

                  // =========================
                  // 5. 물웅덩이
                  // =========================

                  image(
                    'damaged_water1',
                    -5, 690, 255, 50,
                  ),

                  image(
                    'damaged_water2',
                    165, 645, 65, 28,
                  ),

                  // =========================
                  // 6. 분홍 애벌레
                  // =========================

                  movingImage(
                    name: 'damaged_bug2',
                    x: 230,
                    y: 550,
                    width: 190,
                    height: 120,
                    type: 2,
                  ),

                  // =========================
                  // 7. 작은 초록 애벌레
                  // =========================

                  movingImage(
                    name: 'damaged_bug3',
                    x: 265,
                    y: 660,
                    width: 85,
                    height: 85,
                    type: 3,
                  ),

                  // =========================
                  // 8. 우산 쓴 고양이
                  // =========================

                  movingImage(
                    name: 'damaged_cat',
                    x: -5,
                    y: 290,
                    width: 300,
                    height: 435,
                    type: 4,
                  ),

                  // =========================
                  // 9. 아래쪽 잔디
                  // =========================

                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: h * 0.075,
                    height: h * 0.055,
                    child: Image.asset(
                      '$path/healthy_grass.png',
                      fit: BoxFit.fill,
                    ),
                  ),

                  // 회갈색 바닥
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: h * 0.078,
                    child: const ColoredBox(
                      color: Color(0xFFBFB598),
                    ),
                  ),

                  // =========================
                  // 10. 비 내리는 애니메이션
                  // =========================

                  Positioned(
                    top: h * 0.17,
                    left: 0,
                    right: 0,
                    height: h * 0.35,
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: controller,
                        builder: (context, child) {
                          return Stack(
                            clipBehavior: Clip.hardEdge,
                            children: List.generate(10, (index) {
                              final double x =
                                  (index * 0.137 + 0.045) % 1;

                              final double y =
                                  (controller.value * 8 +
                                      index * 0.27) % 1;

                              return Positioned(
                                left: x * w,
                                top: y * h * 0.35,
                                child: Container(
                                  width: w * 0.018,
                                  height: h * 0.055,
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF68D5F6,
                                    ),
                                    borderRadius:
                                    BorderRadius.circular(10),
                                  ),
                                ),
                              );
                            }),
                          );
                        },
                      ),
                    ),
                  ),

                  // =========================
                  // 11. 상단 헤더
                  // =========================

                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: h * 0.08,
                    child: Container(
                      color: const Color(0xFF29AEEF),
                      child: Stack(
                        children: [
                          Center(
                            child: Image.asset(
                              '$path/buggie.png',
                              width: w * 0.36,
                              fit: BoxFit.contain,
                            ),
                          ),

                          Positioned(
                            right: 17,
                            top: 0,
                            bottom: 0,
                            child: GestureDetector(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => const QuestInventoryScreen()),
                                );
                              },
                              child: Icon(
                                Icons.menu,
                                color: Colors.white,
                                size: w * 0.08,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // =========================
                  // 12. 오염도 100% 게이지
                  // =========================

                  Positioned(
                    top: h * 0.105,
                    left: w * 0.095,
                    right: w * 0.095,
                    height: h * 0.043,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0xFFB4B4B4),
                            offset: Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Container(
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.only(
                                  left: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE56767),
                                  borderRadius:
                                  BorderRadius.circular(30),
                                ),
                                child: const Text(
                                  '오염도',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF655032),
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(width: 5),

                            const Padding(
                              padding: EdgeInsets.only(right: 10),
                              child: Text(
                                '100%',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                  color: Color(0xFF655032),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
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