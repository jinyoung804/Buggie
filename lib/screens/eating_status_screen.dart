import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:buggie/widgets/character_animation.dart';

import '../widgets/buggie_menu.dart';
import '../models/fruit.dart';
import '../fruits/eating_fruit.dart';
import '../services/fruit_service.dart';
import '../services/overlay_service.dart';
import '../services/usage_service.dart';

import 'damaged_status_screen.dart';

class EatingStatusScreen extends StatefulWidget {
  final Fruit fruit;
  final int pollution;
  final int? initialUsedMilliseconds;
  final int? limitSeconds;
  final int initialBugCount;

  const EatingStatusScreen({
    super.key,
    required this.fruit,
    required this.pollution,
    this.initialUsedMilliseconds,
    this.limitSeconds,
    this.initialBugCount = 0,
  });

  static const String path = 'assets/images/status';

  @override
  State<EatingStatusScreen> createState() =>
      _EatingStatusScreenState();
}

class _EatingStatusScreenState
    extends State<EatingStatusScreen> {
  final FirebaseService _firebaseService =
  FirebaseService();

  Timer? _timer;

  late int _usageStartTime;
  late int _currentPollution;
  late int _lastBugCount;

  int? _lastSavedPollution;
  int? _effectiveInitialUsedMs;
  int? _effectiveLimitSeconds;

  bool _isLoading = false;
  bool _hasNavigatedToDamaged = false;

  @override
  void initState() {
    super.initState();

    _currentPollution =
        widget.pollution.clamp(0, 100).toInt();

    _lastBugCount = widget.initialBugCount;

    _usageStartTime =
        DateTime.now().millisecondsSinceEpoch;

    _effectiveInitialUsedMs =
        widget.initialUsedMilliseconds;

    _effectiveLimitSeconds = widget.limitSeconds;

    _initTracking();
  }

  // 사용 시간 및 기존 데이터 복구
  Future<void> _initTracking() async {
    if (_effectiveInitialUsedMs != null &&
        _effectiveLimitSeconds != null) {
      _startRealtimeTimer();
      return;
    }

    final data = await _firebaseService.getCurrentFruit();

    if (!mounted || data == null) return;

    if (data['fruitId'] != widget.fruit.id) return;

    final int limitMinutes =
        (data['limitMinutes'] as num?)?.toInt() ??
            widget.fruit.limitMinutes;

    final int limitSec =
        (data['limitSeconds'] as num?)?.toInt() ??
            limitMinutes * 60;

    if (limitSec <= 0) return;

    final int recoveredTotalUsedMs =
        (data['usedMilliseconds'] as num?)?.toInt() ??
            (limitSec +
                ((_currentPollution / 100.0) *
                    FirebaseService.damageLimitSeconds)
                    .round()) *
                1000;

    setState(() {
      _effectiveLimitSeconds = limitSec;

      _effectiveInitialUsedMs = recoveredTotalUsedMs;

      _usageStartTime =
          DateTime.now().millisecondsSinceEpoch;
    });

    _startRealtimeTimer();
  }

  // 1초마다 실제 사용 시간 조회
  void _startRealtimeTimer() {
    _timer?.cancel();

    _updatePollutionAndBugs();

    _timer = Timer.periodic(
      const Duration(seconds: 1),
          (_) {
        _updatePollutionAndBugs();
      },
    );
  }

  // 오염도 및 애벌레 수 갱신
  Future<void> _updatePollutionAndBugs() async {
    if (!mounted ||
        _effectiveInitialUsedMs == null ||
        _effectiveLimitSeconds == null ||
        _effectiveLimitSeconds! <= 0 ||
        _isLoading ||
        _hasNavigatedToDamaged) {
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
          _hasNavigatedToDamaged) {
        return;
      }

      final totalMilliseconds =
          _effectiveInitialUsedMs! + usageTime;

      final totalSeconds =
          totalMilliseconds ~/ 1000;

      final limitSeconds =
      _effectiveLimitSeconds!;

      final status =
      _firebaseService.calculateFruitStatus(
        totalElapsedSeconds: totalSeconds,
        limitSeconds: limitSeconds,
      );

      final int bugCount =
      status['bugCount'] as int;

      final int nextPollution =
      status['pollution'] as int;

      final String stateName =
      status['stateName'] as String;

      final double damageProgress =
      (status['damageProgress'] as num).toDouble();

      debugPrint(
        '[BUGGIE 2단계] '
            'totalSec=$totalSeconds, '
            'limitSec=$limitSeconds, '
            'pollution=$nextPollution, '
            'bugCount=$bugCount',
      );

      // 애벌레 오버레이 표시 및 제거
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

      // 화면 오염도 갱신
      if (nextPollution != _currentPollution) {
        setState(() {
          _currentPollution = nextPollution;
        });
      }

      // Firebase 상태 저장
      if (_lastSavedPollution != nextPollution ||
          stateName == 'damaged') {
        _lastSavedPollution = nextPollution;

        unawaited(
          _firebaseService.updateFruitState(
            fruitState: stateName,
            damageProgress: damageProgress,
            usedMilliseconds: totalMilliseconds,
            limitSeconds: limitSeconds,
          ).then<void>((_) {}),
        );
      }

      // 오염 완료 시 3단계 이동
      if (stateName == 'damaged') {
        if (ModalRoute.of(context)?.isCurrent != true) {
          return;
        }

        _hasNavigatedToDamaged = true;

        _timer?.cancel();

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
      }
    } catch (e) {
      debugPrint(
        '[EatingStatusScreen] 실시간 오염도 갱신 오류: $e',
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
    final double targetPollution =
    _currentPollution.clamp(0, 100).toDouble();

    final isBlueberry =
        widget.fruit.id == 'blueberry';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFF29AEEF),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,

        systemNavigationBarColor:
        Color(0xFFFFE39A),

        systemNavigationBarDividerColor:
        Color(0xFFFFE39A),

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
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;

              // 공통 이미지 배치
              Widget image(
                  String name,
                  double x,
                  double y,
                  double width,
                  double height,
                  ) {
                Widget imageWidget = Image.asset(
                  '${EatingStatusScreen.path}/$name.png',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                );

                // 캐릭터 애니메이션
                switch (name) {
                  case 'eating_bug1':
                    imageWidget = CharacterAnimation(
                      type: MotionType.eatingBug,
                      child: imageWidget,
                    );
                    break;

                  case 'eating_bug2':
                    imageWidget = CharacterAnimation(
                      type: MotionType.crawlingBug,
                      child: imageWidget,
                    );
                    break;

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

              // 오염도 부드럽게 변경
              return TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  begin: targetPollution,
                  end: targetPollution,
                ),

                duration: const Duration(
                  milliseconds: 500,
                ),

                curve: Curves.linear,

                builder: (
                    context,
                    currentPollution,
                    child,
                    ) {
                  final progress =
                      currentPollution / 100;

                  return Stack(
                    clipBehavior: Clip.hardEdge,

                    children: [
                      // 하늘 배경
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

                      // 구름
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

                      // 오염도에 따라 과일 변경
                      Positioned.fill(
                        child: EatingFruit(
                          fruit: widget.fruit,
                          pollution: currentPollution,
                        ),
                      ),

                      // 사다리
                      image(
                        'eating_ladder',
                        isBlueberry ? 225 : 215,
                        isBlueberry ? 495 : 490,
                        isBlueberry ? 88 : 110,
                        isBlueberry ? 176 : 220,
                      ),

                      // 과일을 갉아 먹는 애벌레
                      image(
                        'eating_bug1',
                        isBlueberry ? 170 : 150,
                        isBlueberry ? 370 : 355,
                        isBlueberry ? 124 : 165,
                        isBlueberry ? 146 : 195,
                      ),

                      // 아래쪽 애벌레
                      image(
                        'eating_bug2',
                        isBlueberry ? 10 : -5,
                        isBlueberry ? 575 : 555,
                        isBlueberry ? 173 : 230,
                        isBlueberry ? 135 : 180,
                      ),

                      // 잔디
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: h * 0.075,
                        height: h * 0.055,

                        child: Image.asset(
                          '${EatingStatusScreen.path}/healthy_grass.png',
                          fit: BoxFit.fill,
                          filterQuality:
                          FilterQuality.high,
                        ),
                      ),

                      // 노란색 바닥
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: h * 0.078,

                        child: const ColoredBox(
                          color: Color(0xFFFFE39A),
                        ),
                      ),

                      // 상단 헤더
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: h * 0.08,

                        child: Container(
                          color: const Color(0xFF29AEEF),

                          child: Stack(
                            children: [
                              // BUGGIE 로고
                              Center(
                                child: Image.asset(
                                  '${EatingStatusScreen.path}/buggie.png',
                                  width: w * 0.36,
                                  fit: BoxFit.contain,
                                ),
                              ),

                              // 뒤로가기 버튼
                              const Align(
                                alignment:
                                Alignment.centerLeft,

                                child: Padding(
                                  padding:
                                  EdgeInsets.only(
                                    left: 5,
                                  ),

                                  child:
                                  BuggieBackButton(),
                                ),
                              ),

                              // 햄버거 메뉴
                              const Align(
                                alignment:
                                Alignment.centerRight,

                                child: Padding(
                                  padding:
                                  EdgeInsets.only(
                                    right: 5,
                                  ),

                                  child: BuggieMenu(
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // 오염도 게이지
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
                            padding:
                            const EdgeInsets.all(4),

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