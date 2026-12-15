import 'dart:async';
import 'dart:math' as math;

import 'package:buggie/widgets/character_animation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  State<FruitStatusScreen> createState() => _FruitStatusScreenState();
}

class _FruitStatusScreenState extends State<FruitStatusScreen> {
  static const double designWidth = 402;
  static const double designHeight = 850;
  static const int bugIntervalSeconds = 20; // 타이머 종료 후 5분마다 1마리

  final FirebaseService _firebaseService = FirebaseService();

  Timer? _timer;

  late int _usageStartTime;
  late bool _isDamaged;

  int _lastBugCount = 0;

  bool _isLoading = false;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();

    _isDamaged = widget.initialIsDamaged;

    // 1단계 화면에 들어온 시점부터 추가 사용 시간 측정
    _usageStartTime = DateTime.now().millisecondsSinceEpoch;

    // 바로 사용 시간 및 애벌레 개수 확인
    _updateUsageTime();

    // 1초마다 사용 시간 확인
    _timer = Timer.periodic(
      const Duration(seconds: 1),
          (_) {
        _updateUsageTime();
      },
    );
  }

  // 사용 시간에 따른 애벌레 개수 갱신 및 오염도 1% 이상 시 2단계(EatingStatusScreen) 전환
  Future<void> _updateUsageTime() async {

    if (widget.initialUsedMilliseconds == null ||
        widget.limitSeconds == null) {
      debugPrint(
        '[BUGGIE] null이라 중단됨: initMs=${widget.initialUsedMilliseconds}, limitSec=${widget.limitSeconds}',
      );
      return;
    }

    if (_isLoading || _hasNavigated) return;

    _isLoading = true;

    try {
      final usageTime =
      await UsageService.getUsageTimeSince(_usageStartTime);

      if (!mounted || usageTime == null || _hasNavigated) return;

      final totalMilliseconds =
          widget.initialUsedMilliseconds! + usageTime;

      final totalSeconds = totalMilliseconds ~/ 1000;

      int bugCount = 0;

      if (totalSeconds > widget.limitSeconds!) {
        final exceededSeconds = totalSeconds - widget.limitSeconds!;
        if (exceededSeconds >= bugIntervalSeconds) {
          bugCount = exceededSeconds ~/ bugIntervalSeconds;
        }
      }

      // 현재 Android 오버레이는 최대 6마리
      bugCount = bugCount.clamp(0, 6);
      debugPrint(
        '[BUGGIE] usageTime=$usageTime, totalSec=$totalSeconds, limitSec=${widget.limitSeconds}, bugCount=$bugCount',
      );

      // 애벌레 개수가 바뀌었을 때만 Android에 전달
      if (bugCount != _lastBugCount) {
        _lastBugCount = bugCount;

        if (bugCount > 0) {
          await OverlayService.showWithBugCount(bugCount);
        } else {
          await OverlayService.hide();
        }
      }

      // 진영 기준 오염도 계산
      final status = _firebaseService.calculateFruitStatus(
        totalElapsedSeconds: totalSeconds,
        limitSeconds: widget.limitSeconds!,
      );

      final int pollution = status['pollution'] as int;
      final String stateName = status['stateName'] as String;
      final double damageProgress = status['damageProgress'] as double;

      // 오염도가 1% 이상이 되면 DB 갱신 후 2단계(또는 3단계) 화면으로 자동 전환
      if (pollution >= 1 && mounted && !_hasNavigated) {
        _hasNavigated = true;
        _timer?.cancel();

        await _firebaseService.updateFruitState(
          fruitState: stateName,
          damageProgress: damageProgress,
        );

        if (!mounted) return;

        if (stateName == 'damaged') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => DamagedStatusScreen(
                fruit: widget.fruit,
              ),
            ),
          );
          return;
        }

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => EatingStatusScreen(
              fruit: widget.fruit,
              pollution: pollution,
              initialUsedMilliseconds: totalMilliseconds,
              limitSeconds: widget.limitSeconds,
              initialBugCount: _lastBugCount,
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('애벌레 업데이트 오류: $e');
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
        // 위쪽 상태바
        statusBarColor: Color(0xFF29AEEF),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,

        // 아래쪽 내비게이션 바
        systemNavigationBarColor: Color(0xFFF7DEC8),
        systemNavigationBarDividerColor: Color(0xFFF6DBC5),
        systemNavigationBarIconBrightness: Brightness.dark,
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
                        child: SizedBox(
                          width: designWidth,
                          height: designHeight,

                          // 선택한 과일 전달
                          child: _HealthyScene(
                            fruit: widget.fruit,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // 아래쪽 남는 공간 베이지색 유지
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

  const _HealthyScene({
    required this.fruit,
  });

  static const String statusPath = 'assets/images/status';

  @override
  Widget build(BuildContext context) {
    // 선택한 과일의 설정 가져오기
    final config = fruitConfigMap[fruit.id];

    // 공통 이미지 배치 함수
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

      // 애니메이션이 있는 경우 적용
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
        // 전체 하늘 배경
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
        image(
          'healthy_left_big_cloud',
          8,
          162,
          127,
          73,
          motion: MotionType.slowCloud,
        ),

        // 왼쪽 작은 구름
        image(
          'healthy_left_small_cloud',
          89,
          130,
          74,
          38,
          motion: MotionType.slowCloud,
        ),

        // 오른쪽 구름
        image(
          'healthy_right_cloud',
          262,
          128,
          130,
          73,
          motion: MotionType.slowCloud,
        ),

        // 해
        image(
          'healthy_sun',
          269,
          145,
          123,
          123,
          motion: MotionType.sun,
        ),

        // 선택한 과일에 따라 자동으로 이미지 변경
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

        // 노란색 돗자리
        image(
          'healthy_yellow_carpet',
          0,
          559,
          402,
          181,
        ),

        // 아래쪽 잔디
        image(
          'healthy_grass',
          0,
          733,
          398,
          46,
        ),

        // 고양이
        image(
          'healthy_cat',
          0,
          349,
          211,
          257,
          motion: MotionType.healthyCat,
        ),

        // 애벌레
        image(
          'healthy_bug',
          78,
          505,
          258,
          173,
          motion: MotionType.healthyBug,
        ),

        // 오른쪽 꽃
        image(
          'healthy_flower2',
          343,
          506,
          42,
          77,
        ),

        // 왼쪽 꽃
        image(
          'healthy_flower1',
          9,
          653,
          42,
          77,
        ),

        // 바구니
        image(
          'healthy_basket',
          221,
          610,
          149,
          129,
        ),

        // 베이지색 바닥 배경
        const Positioned(
          left: 0,
          right: 0,
          top: 776,
          bottom: 0,
          child: ColoredBox(
            color: Color(0xFFF6DBC5),
          ),
        ),

        // 베이지색 바닥 이미지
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

        // BUGGIE 로고
        image(
          'buggie',
          146,
          12,
          110,
          32,
        ),

        // 햄버거 메뉴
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
        image(
          'healthy_bar',
          40,
          65,
          321,
          46,
        ),
      ],
    );
  }
}