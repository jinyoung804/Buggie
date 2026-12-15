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

  // 초기 오염도 전달받기
  final int pollution;

  // 실시간 스마트폰 사용 시간 측정을 위한 선택적 파라미터
  // (미리보기 모드나 세션 복구 진입 시에는 null일 수 있음)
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
  State<EatingStatusScreen> createState() => _EatingStatusScreenState();
}

class _EatingStatusScreenState extends State<EatingStatusScreen> {
  static const int bugIntervalSeconds = 300; // 타이머 종료 후 5분마다 1마리

  final FirebaseService _firebaseService = FirebaseService();

  Timer? _timer;
  late int _usageStartTime;
  late int _currentPollution;
  late int _lastBugCount;

  int? _effectiveInitialUsedMs;
  int? _effectiveLimitSeconds;

  bool _isLoading = false;
  bool _hasNavigatedToDamaged = false;

  @override
  void initState() {
    super.initState();

    _currentPollution = widget.pollution.clamp(0, 100);
    _lastBugCount = widget.initialBugCount;
    _usageStartTime = DateTime.now().millisecondsSinceEpoch;

    _effectiveInitialUsedMs = widget.initialUsedMilliseconds;
    _effectiveLimitSeconds = widget.limitSeconds;

    _initTracking();
  }

  Future<void> _initTracking() async {
    // 1단계에서 전달받은 사용 시간이 있다면 바로 실시간 추적 시작
    if (_effectiveInitialUsedMs != null && _effectiveLimitSeconds != null) {
      _startRealtimeTimer();
      return;
    }

    // 앱 재실행 복구(_RestoreSessionScreen)로 바로 들어온 경우 DB에서 기준 시간 복원
    final data = await _firebaseService.getCurrentFruit();
    if (!mounted || data == null) return;

    final int limitMinutes =
        (data['limitMinutes'] as num?)?.toInt() ?? widget.fruit.limitMinutes;
    final int limitSec = limitMinutes * 60;

    if (limitSec <= 0) return;

    // 현재 오염도 퍼센트를 역산하여 시작 시점의 누적 사용 시간 복원
    final double halfLimit = limitSec * 0.5;
    final int recoveredOvertimeSec =
    ((_currentPollution / 100.0) * halfLimit).round();
    final int recoveredTotalUsedMs = (limitSec + recoveredOvertimeSec) * 1000;

    setState(() {
      _effectiveLimitSeconds = limitSec;
      _effectiveInitialUsedMs = recoveredTotalUsedMs;
      _usageStartTime = DateTime.now().millisecondsSinceEpoch;
    });

    _startRealtimeTimer();
  }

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

  Future<void> _updatePollutionAndBugs() async {
    if (_effectiveInitialUsedMs == null ||
        _effectiveLimitSeconds == null ||
        _isLoading ||
        _hasNavigatedToDamaged) {
      return;
    }

    _isLoading = true;

    try {
      final usageTime =
      await UsageService.getUsageTimeSince(_usageStartTime);

      if (!mounted || usageTime == null || _hasNavigatedToDamaged) return;

      final totalMilliseconds = _effectiveInitialUsedMs! + usageTime;
      final totalSeconds = totalMilliseconds ~/ 1000;
      final limitSeconds = _effectiveLimitSeconds!;

      // 1. 친구 로직 그대로 유지: 5분마다 Android 오버레이 애벌레 개수 갱신
      int bugCount = 0;
      if (totalSeconds > limitSeconds) {
        final exceededSeconds = totalSeconds - limitSeconds;
        if (exceededSeconds >= bugIntervalSeconds) {
          bugCount = exceededSeconds ~/ bugIntervalSeconds;
        }
      }
      bugCount = bugCount.clamp(0, 6);

      if (bugCount != _lastBugCount) {
        _lastBugCount = bugCount;
        if (bugCount > 0) {
          await OverlayService.showWithBugCount(bugCount);
        } else {
          await OverlayService.hide();
        }
      }

      // 2. 실시간 오염도 계산
      final status = _firebaseService.calculateFruitStatus(
        totalElapsedSeconds: totalSeconds,
        limitSeconds: limitSeconds,
      );

      final int nextPollution = status['pollution'] as int;
      final String stateName = status['stateName'] as String;
      final double damageProgress = status['damageProgress'] as double;

      // 오염도가 변했을 때만 UI 게이지 갱신 및 DB 동기화
      if (nextPollution != _currentPollution) {
        setState(() {
          _currentPollution = nextPollution;
        });

        await _firebaseService.updateFruitState(
          fruitState: stateName,
          damageProgress: damageProgress,
        );
      }

      // 3. 오염도가 100%에 도달하면 3단계(DamagedStatusScreen)로 자동 전환
      if (nextPollution >= 100 && mounted && !_hasNavigatedToDamaged) {
        _hasNavigatedToDamaged = true;
        _timer?.cancel();

        await _firebaseService.updateFruitState(
          fruitState: 'damaged',
          damageProgress: 1.0,
        );

        if (!mounted) return;

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => DamagedStatusScreen(
              fruit: widget.fruit,
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('[EatingStatusScreen] 실시간 오염도 갱신 오류: $e');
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

    // 블루베리 여부 확인
    final isBlueberry = widget.fruit.id == 'blueberry';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFF29AEEF),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,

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

              // =========================
              // 이미지 및 애니메이션 배치
              // =========================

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

                switch (name) {
                // 과일 위 애벌레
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

              // =========================
              // 오염도 변화 애니메이션
              // =========================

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
                  final progress = currentPollution / 100;

                  return Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      // =========================
                      // 1. 하늘 배경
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

                      // 왼쪽 큰 구름
                      image(
                        'eating_left_big_cloud',
                        -10,
                        185,
                        138,
                        77,
                      ),

                      // 왼쪽 작은 구름
                      image(
                        'eating_left_small_cloud',
                        90,
                        150,
                        80,
                        43,
                      ),

                      // 오른쪽 큰 구름
                      image(
                        'eating_right_cloud',
                        290,
                        145,
                        130,
                        77,
                      ),

                      // 오른쪽 작은 구름
                      image(
                        'eating_right_small_cloud',
                        250,
                        252,
                        110,
                        60,
                      ),

                      // =========================
                      // 3. 선택한 과일
                      // 갉아 먹힌 자국 포함
                      // =========================

                      Positioned.fill(
                        child: EatingFruit(
                          fruit: widget.fruit,
                          pollution: currentPollution,
                        ),
                      ),

                      // =========================
                      // 4. 사다리
                      // =========================

                      image(
                        'eating_ladder',
                        isBlueberry ? 225 : 215,
                        isBlueberry ? 495 : 490,
                        isBlueberry ? 88 : 110,
                        isBlueberry ? 176 : 220,
                      ),

                      // =========================
                      // 5. 과일 위 애벌레
                      // =========================

                      image(
                        'eating_bug1',
                        isBlueberry ? 170 : 150,
                        isBlueberry ? 370 : 355,
                        isBlueberry ? 124 : 165,
                        isBlueberry ? 146 : 195,
                      ),

                      // =========================
                      // 6. 바닥 애벌레
                      // =========================

                      image(
                        'eating_bug2',
                        isBlueberry ? 10 : -5,
                        isBlueberry ? 575 : 555,
                        isBlueberry ? 173 : 230,
                        isBlueberry ? 135 : 180,
                      ),

                      // =========================
                      // 7. 아래쪽 잔디
                      // =========================

                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: h * 0.075,
                        height: h * 0.055,
                        child: Image.asset(
                          '${EatingStatusScreen.path}/healthy_grass.png',
                          fit: BoxFit.fill,
                          filterQuality: FilterQuality.high,
                        ),
                      ),

                      // =========================
                      // 8. 노란색 바닥
                      // =========================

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
                      // 9. 상단 파란색 헤더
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
                              // BUGGIE 로고
                              Center(
                                child: Image.asset(
                                  '${EatingStatusScreen.path}/buggie.png',
                                  width: w * 0.36,
                                  fit: BoxFit.contain,
                                ),
                              ),

                              const Align(
                                alignment: Alignment.centerLeft,
                                child: Padding(
                                  padding: EdgeInsets.only(left: 5),
                                  child: BuggieBackButton(),
                                ),
                              ),

                              const Align(
                                alignment: Alignment.centerRight,
                                child: Padding(
                                  padding: EdgeInsets.only(right: 5),
                                  child: BuggieMenu(color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // =========================
                      // 10. 오염도 게이지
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
                                    alignment: Alignment.centerLeft,
                                    children: [
                                      // 노란색 게이지
                                      FractionallySizedBox(
                                        widthFactor: progress,
                                        heightFactor: 1,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFFD36B),
                                            borderRadius:
                                            BorderRadius.circular(30),
                                          ),
                                        ),
                                      ),

                                      // 오염도 텍스트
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

                                const SizedBox(width: 5),

                                // 오염도 퍼센트
                                Padding(
                                  padding: const EdgeInsets.only(right: 10),
                                  child: Text(
                                    '${currentPollution.round()}%',
                                    style: const TextStyle(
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
              );
            },
          ),
        ),
      ),
    );
  }
}
