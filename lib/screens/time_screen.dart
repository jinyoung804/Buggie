import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../models/fruit.dart';
import 'fruit_status_screen.dart';

class TimerScreen extends StatefulWidget {
  final Fruit fruit;

  const TimerScreen({
    super.key,
    required this.fruit,
  });

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> {
  // 개발용 테스트 설정
  // true면 30초, false면 과일별 실제 제한시간으로 실행
  static const bool useTestTimer = true;
  static const int testTimerSeconds = 30;

  Timer? _timer;

  late DateTime _endTime;
  late Duration _remainingDuration;

  bool _isPaused = false;
  bool _hasFinished = false;

  // 전체 타이머 시간
  int get totalDurationSeconds {
    if (useTestTimer) {
      return testTimerSeconds;
    }

    return widget.fruit.limitMinutes * 60;
  }

  // 남은 시간 비율
  double get remainingProgress {
    if (totalDurationSeconds <= 0) {
      return 0;
    }

    return (_remainingDuration.inSeconds / totalDurationSeconds)
        .clamp(0.0, 1.0);
  }

  // 지나간 시간 비율
  double get elapsedProgress {
    return (1.0 - remainingProgress).clamp(0.0, 1.0);
  }

  // 현재 휴대폰 시각
  String get currentClockTime {
    final now = DateTime.now();

    final hour = now.hour.toString().padLeft(2, '0');
    final minute = now.minute.toString().padLeft(2, '0');

    return '$hour:$minute';
  }

  // 남은 시간 표시
  String get formattedRemainingTime {
    final hours = _remainingDuration.inHours;
    final minutes = _remainingDuration.inMinutes.remainder(60);
    final seconds = _remainingDuration.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${seconds.toString().padLeft(2, '0')}';
    }

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();

    _remainingDuration = Duration(
      seconds: totalDurationSeconds,
    );

    _endTime = DateTime.now().add(_remainingDuration);

    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();

    _timer = Timer.periodic(
      const Duration(seconds: 1),
          (_) {
        _updateTimer();
      },
    );
  }

  void _updateTimer() {
    if (_isPaused) {
      // 일시정지 상태에서도 현재 시각은 갱신
      if (mounted) {
        setState(() {});
      }
      return;
    }

    final difference = _endTime.difference(DateTime.now());

    if (difference.inMilliseconds <= 0) {
      _finishTimer();
      return;
    }

    // 한 번에 2초씩 줄어드는 현상 방지
    final remainingSeconds =
    (difference.inMilliseconds / 1000).ceil();

    if (!mounted) {
      return;
    }

    setState(() {
      _remainingDuration = Duration(
        seconds: remainingSeconds,
      );
    });
  }

  void _finishTimer() {
    _timer?.cancel();

    // 여러 번 화면 이동하는 것 방지
    if (_hasFinished) {
      return;
    }

    _hasFinished = true;

    if (!mounted) {
      return;
    }

    setState(() {
      _remainingDuration = Duration.zero;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => FruitStatusScreen(
            fruit: widget.fruit,
          ),
        ),
      );
    });
  }

  void _togglePause() {
    if (_hasFinished) {
      return;
    }

    if (_isPaused) {
      // 다시 시작할 때 남은 시간으로 종료 시각 재설정
      _endTime = DateTime.now().add(_remainingDuration);

      setState(() {
        _isPaused = false;
      });
    } else {
      // 일시정지 직전 남은 시간 저장
      final difference = _endTime.difference(DateTime.now());

      final remainingSeconds = difference.inMilliseconds <= 0
          ? 0
          : (difference.inMilliseconds / 1000).ceil();

      setState(() {
        _remainingDuration = Duration(
          seconds: remainingSeconds,
        );

        _isPaused = true;
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage(
              'assets/images/time_screen_background.png',
            ),
            fit: BoxFit.cover,
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 16,
              ),
              child: Column(
                children: [
                  // 상단 진행 바와 일시정지 버튼
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFF299BF2),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xFF1D7CBD),
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.all(4),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Stack(
                              children: [
                                FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: remainingProgress,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF8DE855),
                                      borderRadius:
                                      BorderRadius.circular(16),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 16),

                      GestureDetector(
                        onTap: _togglePause,
                        child: Opacity(
                          opacity: _isPaused ? 0.6 : 1,
                          child: Image.asset(
                            'assets/images/pause_button.png',
                            width: 50,
                            height: 50,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // 고양이 타이머
                  Transform.translate(
                    offset: const Offset(0, -10),
                    child: Center(
                      child: SizedBox(
                        width: 600,
                        height: 600,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Image.asset(
                              'assets/images/cat_clock.png',
                              width: 600,
                              height: 600,
                              fit: BoxFit.contain,
                            ),

                            // 시간이 지날수록 주황색 영역 증가
                            Positioned(
                              left: 58,
                              child: SizedBox(
                                width: 265,
                                height: 265,
                                child: CustomPaint(
                                  painter: OrangeClockProgressPainter(
                                    progress: elapsedProgress,
                                  ),
                                ),
                              ),
                            ),

                            Positioned(
                              left: 143,
                              child: Image.asset(
                                'assets/images/cat_clock_face.png',
                                width: 100,
                                height: 100,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 1),

                  // 하단 시계 카드
                  Transform.translate(
                    offset: const Offset(0, -100),
                    child: Container(
                      width: 260,
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                        horizontal: 20,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0xFF43A3E2),
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // 남은 시간
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Image.asset(
                                'assets/images/clock.png',
                                width: 20,
                                height: 20,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                formattedRemainingTime,
                                style: const TextStyle(
                                  color: Color(0xFF51C0FF),
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 2),

                          // 현재 시각
                          Text(
                            currentClockTime,
                            style: const TextStyle(
                              color: Color(0xFF2FA2FF),
                              fontSize: 48,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1,
                            ),
                          ),

                          const Text(
                            'Current Time',
                            style: TextStyle(
                              color: Color(0xFF75C7FF),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),

                          if (_isPaused)
                            const Padding(
                              padding: EdgeInsets.only(top: 4),
                              child: Text(
                                'PAUSED',
                                style: TextStyle(
                                  color: Color(0xFFFF8A65),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),

                          if (useTestTimer)
                            const Padding(
                              padding: EdgeInsets.only(top: 4),
                              child: Text(
                                'TEST MODE',
                                style: TextStyle(
                                  color: Colors.redAccent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// 고양이 시계의 주황색 진행 영역
class OrangeClockProgressPainter extends CustomPainter {
  final double progress;

  OrangeClockProgressPainter({
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFFC076)
      ..style = PaintingStyle.fill;

    final center = Offset(
      size.width / 2,
      size.height / 2,
    );

    final radius = size.width / 2;

    const startAngle = -pi / 2;

    final sweepAngle =
        2 * pi * progress.clamp(0.0, 1.0);

    canvas.drawArc(
      Rect.fromCircle(
        center: center,
        radius: radius,
      ),
      startAngle,
      sweepAngle,
      true,
      paint,
    );
  }

  @override
  bool shouldRepaint(
      covariant OrangeClockProgressPainter oldDelegate,
      ) {
    return oldDelegate.progress != progress;
  }
}