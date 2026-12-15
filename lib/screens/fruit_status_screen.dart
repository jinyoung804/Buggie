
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

    if (initialMs != null &&
        limitSec != null &&
        limitSec > 0) {
      _currentPollution =
      _firebaseService.calculateFruitStatus(
        totalElapsedSeconds: initialMs ~/ 1000,
        limitSeconds: limitSec,
      )['pollution'] as int;
    }

    // 추가 사용 시간 측정 시작
    _usageStartTime =
        DateTime.now().millisecondsSinceEpoch;

    _updateUsageTime();

    // 1초마다 사용 시간 확인
    _timer = Timer.periodic(
      const Duration(seconds: 1),
          (_) {
        _updateUsageTime();
      },
    );
  }

  // 실시간 오염도 및 애벌레 개수 갱신
  Future<void> _updateUsageTime() async {
    if (_isDamaged ||
        _isLoading ||
        _hasNavigated) {
      return;
    }

    final initialMs = widget.initialUsedMilliseconds;
    final limitSec = widget.limitSeconds;

    if (initialMs == null ||
        limitSec == null ||
        limitSec <= 0) {
      debugPrint(
        '[BUGGIE] 시간 정보 없음: '
            'initialMs=$initialMs, limitSec=$limitSec',
      );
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

      // 공통 오염도 및 애벌레 계산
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
      status['damageProgress'] as double;

      debugPrint(
        '[BUGGIE 1단계] '
            'totalSec=$totalSeconds, '
            'limitSec=$limitSec, '
            'pollution=$pollution, '
            'bugCount=$bugCount',
      );

      // 애벌레 수가 변경되었을 때 오버레이 갱신
      // 3단계에서는 오버레이 제거
      if (stateName == 'damaged' ||
          bugCount != _lastBugCount) {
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

      // 오염도 및 사용 시간 DB 저장
      // DB 응답 때문에 타이머가 멈추지 않도록 처리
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

      // 1단계 오염도 게이지 갱신
      if (_currentPollution != pollution) {
        setState(() {
          _currentPollution = pollution;
        });
      }

      // 아직 건강한 과일이면 화면 유지
      if (stateName == 'healthy') return;

      _hasNavigated = true;
      _timer?.cancel();

      // 3단계: 썩은 과일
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
        // 2단계: 갉아 먹히는 과일
        // 기존 사용 시간 및 애벌레 개수 전달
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
                      child: Transform.scale(
                        scale: scale,
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: designWidth,
                          height: designHeight,
                          child: _HealthyScene(
                            fruit: widget.fruit,
                            pollution:
                            _currentPollution,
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

        // 왼쪽 큰 구름
        image(
          'healthy_left_big_cloud',
          8, 162, 127, 73,
          motion: MotionType.slowCloud,
        ),

        // 왼쪽 작은 구름
        image(
          'healthy_left_small_cloud',
          89, 130, 74, 38,
          motion: MotionType.slowCloud,
        ),

        // 오른쪽 구름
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

        // 선택한 과일 이미지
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
          0, 559, 402, 181,
        ),

        // 아래쪽 잔디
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

        // 오른쪽 꽃
        image(
          'healthy_flower2',
          343, 506, 42, 77,
        ),

        // 왼쪽 꽃
        image(
          'healthy_flower1',
          9, 653, 42, 77,
        ),

        // 바구니
        image(
          'healthy_basket',
          221, 610, 149, 129,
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
          146, 12, 110, 32,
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

        // 오염도 0%일 때 기존 이미지 유지
        if (pollution == 0)
          image(
            'healthy_bar',
            40, 65, 321, 46,
          )
        else
        // 오염도가 증가하면 실시간 게이지 표시
          Positioned(
            left: 40,
            top: 65,
            width: 321,
            height: 46,
            child: Container(
              padding: const EdgeInsets.all(4),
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
              child: Row(
                children: [
                  Expanded(
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        FractionallySizedBox(
                          widthFactor:
                          pollution.clamp(0, 100) /
                              100,
                          heightFactor: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color:
                              const Color(0xFFFFD36B),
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
                    padding:
                    const EdgeInsets.symmetric(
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
