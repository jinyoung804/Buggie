import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:buggie/widgets/character_animation.dart';
import '../models/fruit.dart';

class EatingStatusScreen extends StatelessWidget {
  final Fruit fruit;

  // 예린이가 계산한 오염도를 전달받을 변수
  final int pollution;

  const EatingStatusScreen({
    super.key,
    required this.fruit,
    required this.pollution,
  });

  static const String path = 'assets/images/status';

  @override
  Widget build(BuildContext context) {
    final double targetPollution =
    pollution.clamp(0, 100).toDouble();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFF29AEEF),
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: Color(0xFFFFE39A),
        systemNavigationBarDividerColor: Color(0xFFFFE39A),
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

              // 일반 이미지 및 애니메이션 배치
              Widget image(
                  String name,
                  double x,
                  double y,
                  double width,
                  double height,
                  ) {
                Widget imageWidget = Image.asset(
                  '$path/$name.png',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                );

                // 이미지 이름에 따라 애니메이션 적용
                switch (name) {

                // 사과 위 애벌레
                  case 'eating_bug1':
                    imageWidget = CharacterAnimation(
                      type: MotionType.eatingBug,
                      child: imageWidget,
                    );
                    break;

                // 바닥 애벌레
                  case 'eating_bug2':
                    imageWidget = CharacterAnimation(
                      type: MotionType.crawlingBug,
                      child: imageWidget,
                    );
                    break;

                // 구름
                  case 'eating_left_big_cloud':
                  case 'eating_left_small_cloud':
                  case 'eating_right_cloud':
                  case 'eating_right_small_cloud':
                    imageWidget = CharacterAnimation(
                      type: MotionType.fastCloud,
                      child: imageWidget,
                    );
                    break;
                }

                return Positioned(
                  left: w * x / 402,
                  top: h * y / 850,
                  width: w * width / 402,
                  height: h * height / 850,
                  child: imageWidget,
                );
              }

              // 오염도에 따라 갉아 먹힌 자국이 커지는 함수
              Widget buildBite({
                required String imageName,
                required double x,
                required double y,
                required double size,
                required double start,
                required double end,
                required double currentPollution,
                double angle = 0,
              }) {
                final double progress =
                ((currentPollution - start) / (end - start))
                    .clamp(0.0, 1.0)
                    .toDouble();

                final double scale =
                Curves.easeInOut.transform(progress);

                return Positioned(
                  left: w * (x - size / 2) / 402,
                  top: h * (y - size / 2) / 850,
                  width: w * size / 402,
                  height: h * size / 850,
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

              // 오염도 변화 애니메이션
              return TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  begin: targetPollution,
                  end: targetPollution,
                ),
                duration: const Duration(milliseconds: 500),
                curve: Curves.linear,
                builder: (context, currentPollution, child) {
                  final progress = currentPollution / 100;

                  return Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      // =========================
                      // 1. 배경
                      // =========================

                      const Positioned.fill(
                        child: ColoredBox(
                          color: Color(0xFFB4E1FF),
                        ),
                      ),

                      // 초록색 땅
                      Positioned(
                        top: h * 0.585,
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: const ColoredBox(
                          color: Color(0xFF08C94C),
                        ),
                      ),

                      // =========================
                      // 2. 구름
                      // =========================

                      image(
                        'eating_left_big_cloud',
                        -10, 185, 138, 77,
                      ),

                      image(
                        'eating_left_small_cloud',
                        90, 150, 80, 43,
                      ),

                      image(
                        'eating_right_cloud',
                        290, 145, 130, 77,
                      ),

                      image(
                        'eating_right_small_cloud',
                        250, 252, 110, 60,
                      ),

                      // =========================
                      // 3. 사과
                      // =========================

                      image(
                        'eating_apple',
                        22, 235, 346, 375,
                      ),

                      // =========================
                      // 4. 갉아 먹히는 효과
                      // =========================

                      // 첫 번째 자국 : 왼쪽 위
                      buildBite(
                        imageName: 'eating_bite1',
                        x: 102.5,
                        y: 377.5,
                        size: 105,
                        start: 26,
                        end: 40,
                        currentPollution: currentPollution,
                      ),

                      // 두 번째 자국 : 오른쪽
                      buildBite(
                        imageName: 'eating_bite2',
                        x: 306,
                        y: 431,
                        size: 82,
                        start: 51,
                        end: 65,
                        currentPollution: currentPollution,
                      ),

                      // 세 번째 자국 : 왼쪽 아래
                      buildBite(
                        imageName: 'eating_bite2',
                        x: 100,
                        y: 475,
                        size: 95,
                        start: 60,
                        end: 95,
                        angle: 0.4,
                        currentPollution: currentPollution,
                      ),

                      // 네 번째 자국 : 오른쪽 위
                      buildBite(
                        imageName: 'eating_bite1',
                        x: 255,
                        y: 340,
                        size: 75,
                        start: 73,
                        end: 98,
                        angle: -0.5,
                        currentPollution: currentPollution,
                      ),

                      // 다섯 번째 자국 : 중앙 왼쪽
                      buildBite(
                        imageName: 'eating_bite1',
                        x: 145,
                        y: 425,
                        size: 65,
                        start: 86,
                        end: 100,
                        angle: 0.8,
                        currentPollution: currentPollution,
                      ),

                      // =========================
                      // 5. 사다리 및 애벌레
                      // =========================

                      // 사다리
                      image(
                        'eating_ladder',
                        215, 490, 110, 220,
                      ),

                      // 사과 위 애벌레
                      image(
                        'eating_bug1',
                        150, 355, 165, 195,
                      ),

                      // 바닥 애벌레
                      image(
                        'eating_bug2',
                        -5, 555, 230, 180,
                      ),

                      // =========================
                      // 6. 잔디 및 바닥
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

                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: h * 0.078,
                        child: const ColoredBox(
                          color: Color(0xFFFFE39A),
                        ),
                      ),

                      // =========================
                      // 7. 상단 헤더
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
                                child: Icon(
                                  Icons.menu,
                                  color: Colors.white,
                                  size: w * 0.08,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // =========================
                      // 8. 오염도 게이지
                      // =========================

                      Positioned(
                        top: h * 0.105,
                        left: w * 0.095,
                        right: w * 0.095,
                        height: h * 0.043,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius:
                            BorderRadius.circular(30),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xFF36A9EF),
                                offset: Offset(0, 5),
                              ),
                            ],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Stack(
                                    alignment:
                                    Alignment.centerLeft,
                                    children: [
                                      FractionallySizedBox(
                                        widthFactor: progress,
                                        heightFactor: 1,
                                        child: Container(
                                          decoration:
                                          BoxDecoration(
                                            color: const Color(
                                              0xFFFFD36B,
                                            ),
                                            borderRadius:
                                            BorderRadius
                                                .circular(30),
                                          ),
                                        ),
                                      ),

                                      const Padding(
                                        padding:
                                        EdgeInsets.only(
                                          left: 8,
                                        ),
                                        child: Text(
                                          '오염도',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight:
                                            FontWeight.bold,
                                            color: Color(
                                              0xFF655032,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(width: 5),

                                Padding(
                                  padding:
                                  const EdgeInsets.only(
                                    right: 10,
                                  ),
                                  child: Text(
                                    '${currentPollution.round()}%',
                                    style: const TextStyle(
                                      fontWeight:
                                      FontWeight.w900,
                                      fontSize: 14,
                                      color: Color(
                                        0xFF655032,
                                      ),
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
              );
            },
          ),
        ),
      ),
    );
  }
}