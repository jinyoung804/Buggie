import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:buggie/widgets/character_animation.dart';

import '../widgets/buggie_menu.dart';
import '../models/fruit.dart';
import '../fruits/fruit_config_map.dart';
import '../services/fruit_service.dart';
import '../services/usage_service.dart';
import '../services/overlay_service.dart';

import 'damaged_status_screen.dart';
import 'eating_status_screen.dart';

class FruitStatusScreen extends StatefulWidget {
  final Fruit fruit;
  final int? initialUsedMilliseconds;
  final int? limitSeconds;
  final bool initialIsDamaged;

  const FruitStatusScreen({
    super.key,
    required this.fruit,
    this.initialUsedMilliseconds,
    this.limitSeconds,
    this.initialIsDamaged = false,
  });

  @override
  State<FruitStatusScreen> createState() =>
      _FruitStatusScreenState();
}

class _FruitStatusScreenState
    extends State<FruitStatusScreen> {
  static const double designWidth = 402;
  static const double designHeight = 850;

  final FirebaseService _firebaseService =
  FirebaseService();

  Timer? _timer;

  late int _usageStartTime;
  late bool _isDamaged;

  int _lastBugCount = 0;
  int _currentPollution = 0;

  int? _lastSavedPollution;

  bool _isLoading = false;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();

    _isDamaged = widget.initialIsDamaged;

    final initialMs = widget.initialUsedMilliseconds;
    final limitSec = widget.limitSeconds;

    _usageStartTime =
        DateTime.now().millisecondsSinceEpoch;

    if (_isDamaged ||
        initialMs == null ||
        limitSec == null ||
        limitSec <= 0) {
      return;
    }

    _currentPollution =
    _firebaseService.calculateFruitStatus(
      totalElapsedSeconds: initialMs ~/ 1000,
      limitSeconds: limitSec,
    )['pollution'] as int;

    _updateUsageTime();

    _timer = Timer.periodic(
      const Duration(seconds: 1),
          (_) {
        _updateUsageTime();
      },
    );
  }

  // 실제 스마트폰 사용 시간 및 오염도 갱신
  Future<void> _updateUsageTime() async {
    if (!mounted ||
        _isDamaged ||
        _isLoading ||
        _hasNavigated) {
      return;
    }

    final initialMs = widget.initialUsedMilliseconds;
    final limitSec = widget.limitSeconds;

    if (initialMs == null ||
        limitSec == null ||
        limitSec <= 0) {
      return;
    }

    _isLoading = true;

    try {
      final usageTime =
      await UsageService.getUsageTimeSince(
        _usageStartTime,
      );

      if (!mounted ||
          usageTime == null ||
          _hasNavigated) {
        return;
      }

      final totalMilliseconds =
          initialMs + usageTime;

      final totalSeconds =
          totalMilliseconds ~/ 1000;

      final status =
      _firebaseService.calculateFruitStatus(
        totalElapsedSeconds: totalSeconds,
        limitSeconds: limitSec,
      );

      final int bugCount =
      status['bugCount'] as int;

      final int pollution =
      status['pollution'] as int;

      final String stateName =
      status['stateName'] as String;

      final double damageProgress =
      (status['damageProgress'] as num).toDouble();

      debugPrint(
        '[BUGGIE 1단계] '
            'totalSec=$totalSeconds, '
            'limitSec=$limitSec, '
            'pollution=$pollution, '
            'bugCount=$bugCount',
      );

      // 애벌레 오버레이 조절
      if (stateName == 'damaged') {
        await OverlayService.hide();
        _lastBugCount = 0;
      } else if (bugCount != _lastBugCount) {
        if (bugCount > 0) {
          await OverlayService.showWithBugCount(
            bugCount,
          );
        } else {
          await OverlayService.hide();
        }

        _lastBugCount = bugCount;
      }

      if (!mounted) return;

      // Firebase 상태 저장
      if (_lastSavedPollution != pollution ||
          stateName != 'healthy') {
        _lastSavedPollution = pollution;

        unawaited(
          _firebaseService.updateFruitState(
            fruitState: stateName,
            damageProgress: damageProgress,
            usedMilliseconds: totalMilliseconds,
            limitSeconds: limitSec,
          ).then<void>((_) {}),
        );
      }

      // 오염도 갱신
      if (_currentPollution != pollution) {
        setState(() {
          _currentPollution = pollution;
        });
      }

      if (stateName == 'healthy') return;

      // 가이드 또는 미션 현황을 보고 있으면
      // 해당 화면을 닫은 후 단계 이동
      if (ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      _hasNavigated = true;
      _timer?.cancel();

      // 완전 오염
      if (stateName == 'damaged') {
        unawaited(
          _firebaseService
              .stopTimer()
              .then<void>((_) {}),
        );

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => DamagedStatusScreen(
              fruit: widget.fruit,
            ),
          ),
        );
      } else {
        // 오염 진행 단계
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => EatingStatusScreen(
              fruit: widget.fruit,
              pollution: pollution,
              initialUsedMilliseconds:
              totalMilliseconds,
              limitSeconds: limitSec,
              initialBugCount: _lastBugCount,
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint(
        '[BUGGIE 1단계] 갱신 오류: $e',
      );
    } finally {
      _isLoading = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isDamaged) {
      return DamagedStatusScreen(
        fruit: widget.fruit,
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFF29AEEF),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFFF7DEC8),
        systemNavigationBarDividerColor:
        Color(0xFFF6DBC5),
        systemNavigationBarIconBrightness:
        Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),

      child: Scaffold(
        backgroundColor: const Color(0xFF29AEEF),

        body: SafeArea(
          bottom: false,

          child: LayoutBuilder(
            builder: (context, constraints) {
              final double scale = math.min(
                constraints.maxWidth / designWidth,
                constraints.maxHeight / designHeight,
              );

              final double sceneWidth =
                  designWidth * scale;

              final double sceneHeight =
                  designHeight * scale;

              return Column(
                children: [
                  Align(
                    alignment: Alignment.topCenter,

                    child: SizedBox(
                      width: sceneWidth,
                      height: sceneHeight,

                      child: FittedBox(
                        fit: BoxFit.contain,
                        alignment: Alignment.topCenter,

                        child: SizedBox(
                          width: designWidth,
                          height: designHeight,

                          child: _HealthyScene(
                            fruit: widget.fruit,
                            pollution: _currentPollution,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const Expanded(
                    child: SizedBox.expand(
                      child: ColoredBox(
                        color: Color(0xFFF6DBC5),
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

class _HealthyScene extends StatelessWidget {
  final Fruit fruit;
  final int pollution;

  const _HealthyScene({
    required this.fruit,
    required this.pollution,
  });

  static const String statusPath =
      'assets/images/status';

  @override
  Widget build(BuildContext context) {
    final config = fruitConfigMap[fruit.id];

    // 공통 이미지 배치
    Widget image(
        String name,
        double left,
        double top,
        double width,
        double height, {
          MotionType? motion,
        }) {
      Widget imageWidget = Image.asset(
        '$statusPath/$name.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      );

      if (motion != null) {
        imageWidget = CharacterAnimation(
          type: motion,
          child: imageWidget,
        );
      }

      return Positioned(
        left: left,
        top: top,
        width: width,
        height: height,
        child: imageWidget,
      );
    }

    return Stack(
      clipBehavior: Clip.hardEdge,

      children: [
        // 하늘 배경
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

        // 구름
        image(
          'healthy_left_big_cloud',
          8, 162, 127, 73,
          motion: MotionType.slowCloud,
        ),

        image(
          'healthy_left_small_cloud',
          89, 130, 74, 38,
          motion: MotionType.slowCloud,
        ),

        image(
          'healthy_right_cloud',
          262, 128, 130, 73,
          motion: MotionType.slowCloud,
        ),

        // 해
        image(
          'healthy_sun',
          269, 145, 123, 123,
          motion: MotionType.sun,
        ),

        // 선택한 과일
        Positioned(
          left: config?.left ?? 39,
          top: config?.top ?? 189,
          width: config?.width ?? 331,
          height: config?.height ?? 372,

          child: Image.asset(
            config?.healthyImage ?? fruit.imagePath,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),

        // 돗자리
        image(
          'healthy_yellow_carpet',
          0, 559, 402, 181,
        ),

        // 잔디
        image(
          'healthy_grass',
          0, 733, 398, 46,
        ),

        // 고양이
        image(
          'healthy_cat',
          0, 349, 211, 257,
          motion: MotionType.healthyCat,
        ),

        // 애벌레
        image(
          'healthy_bug',
          78, 505, 258, 173,
          motion: MotionType.healthyBug,
        ),

        // 꽃
        image(
          'healthy_flower2',
          343, 506, 42, 77,
        ),

        image(
          'healthy_flower1',
          9, 653, 42, 77,
        ),

        // 바구니
        image(
          'healthy_basket',
          221, 610, 149, 129,
        ),

        // 베이지색 바닥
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

        // 상단 헤더
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 56,

          child: ColoredBox(
            color: Color(0xFF29AEEF),
          ),
        ),

        // BUGGIE 로고
        image(
          'buggie',
          146, 12, 110, 32,
        ),

        // 뒤로가기
        const Positioned(
          top: 4,
          left: 5,
          width: 48,
          height: 48,

          child: BuggieBackButton(),
        ),

        // 햄버거 메뉴
        const Positioned(
          top: 4,
          right: 5,
          width: 48,
          height: 48,

          child: BuggieMenu(
            color: Colors.white,
          ),
        ),

        // 오염도 게이지
        if (pollution == 0)
          image(
            'healthy_bar',
            40, 65, 321, 46,
          )
        else
          Positioned(
            left: 40,
            top: 65,
            width: 321,
            height: 46,

            child: Container(
              padding: const EdgeInsets.all(4),

              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(30),

                boxShadow: const [
                  BoxShadow(
                    color: Color(0xFF36A9EF),
                    offset: Offset(0, 5),
                  ),
                ],
              ),

              child: Row(
                children: [
                  Expanded(
                    child: Stack(
                      alignment: Alignment.centerLeft,

                      children: [
                        FractionallySizedBox(
                          widthFactor:
                          pollution.clamp(0, 100) / 100,
                          heightFactor: 1,

                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFD36B),
                              borderRadius:
                              BorderRadius.circular(30),
                            ),
                          ),
                        ),

                        const Padding(
                          padding: EdgeInsets.only(left: 8),

                          child: Text(
                            '오염도',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF655032),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                    ),

                    child: Text(
                      '$pollution%',

                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF655032),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}