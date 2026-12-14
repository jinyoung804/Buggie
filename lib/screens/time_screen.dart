import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../models/fruit.dart';
import '../services/usage_service.dart';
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
  // true : 30초 테스트
  // false : 과일별 실제 제한 시간
  static const bool useTestTimer = true;
  static const int testTimerSeconds = 30;

  // 미션 이름 입력 컨트롤러
  final TextEditingController _missionController =
      TextEditingController();

  // 사용자가 입력한 미션 이름
  String _missionTitle = '';

  // 사용 시간 갱신 타이머
  Timer? _timer;

  // 실제 사용 시간 측정 시작 시각
  int? _usageStartTime;

  // 일시정지 전까지 누적된 사용 시간
  int _pausedUsedMilliseconds = 0;

  // 실제 스마트폰 사용 시간
  int _usedSeconds = 0;

  // 현재까지 누적된 사용 시간(ms)
  int _totalUsedMilliseconds = 0;

  bool _isStarted = false;
  bool _isPaused = false;
  bool _hasFinished = false;

  // 전체 타이머 시간
  int get totalDurationSeconds {
    if (useTestTimer) {
      return testTimerSeconds;
    }

    return widget.fruit.limitMinutes * 60;
  }

  // 제한 시간 텍스트
  String get limitTimeText {
    if (useTestTimer) {
      return '$testTimerSeconds초';
    }

    final minutes = widget.fruit.limitMinutes;

    if (minutes >= 60) {
      final hours = minutes ~/ 60;
      final remainingMinutes = minutes % 60;

      if (remainingMinutes == 0) {
        return '$hours시간';
      }

      return '$hours시간 $remainingMinutes분';
    }

    return '$minutes분';
  }

  // 남은 시간
  Duration get _remainingDuration {
    final remaining = totalDurationSeconds - _usedSeconds;

    return Duration(
      seconds: remaining.clamp(0, totalDurationSeconds),
    );
  }

  // 남은 시간 비율
  double get remainingProgress {
    if (totalDurationSeconds <= 0) {
      return 0;
    }

    return (_remainingDuration.inSeconds / totalDurationSeconds)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  // 지나간 시간 비율
  double get elapsedProgress {
    return (1.0 - remainingProgress)
        .clamp(0.0, 1.0)
        .toDouble();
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
    final totalSeconds = _remainingDuration.inSeconds;

    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds ~/ 60) % 60;
    final seconds = totalSeconds % 60;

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
  }

  // 미션 시작
  void _startMission() {
    if (_isStarted || _hasFinished) {
      return;
    }

    FocusScope.of(context).unfocus();

    final inputTitle = _missionController.text.trim();

    setState(() {
      _missionTitle = inputTitle.isEmpty
          ? '핸드폰 $limitTimeText만 보기'
          : inputTitle;

      _isStarted = true;
      _isPaused = false;

      // START 버튼을 누른 순간부터 사용 시간 측정
      _usageStartTime = DateTime.now().millisecondsSinceEpoch;

      _pausedUsedMilliseconds = 0;
      _totalUsedMilliseconds = 0;
      _usedSeconds = 0;
    });

    // 1초마다 실제 사용 시간 갱신
    _timer?.cancel();

    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        _loadUsageTime();
      },
    );

    // 처음 사용 시간 조회
    _loadUsageTime();
  }

  // 실제 스마트폰 사용 시간 가져오기
  Future<void> _loadUsageTime() async {
    if (!_isStarted || _isPaused || _hasFinished) {
      return;
    }

    final startTime = _usageStartTime;

    if (startTime == null) {
      return;
    }

    final usageTime = await UsageService.getUsageTimeSince(
      startTime,
    );

    if (!mounted || usageTime == null || _isPaused) {
      return;
    }

    // 이전 일시정지 시간 + 현재 사용 시간
    final totalMilliseconds =
        _pausedUsedMilliseconds + usageTime;

    final totalSeconds = totalMilliseconds ~/ 1000;

    if (totalSeconds >= totalDurationSeconds) {
      _finishTimer();
      return;
    }

    setState(() {
      _totalUsedMilliseconds = totalMilliseconds;
      _usedSeconds = totalSeconds;
    });
  }

  // 타이머 종료
  void _finishTimer() {
    if (_hasFinished || !mounted) {
      return;
    }

    _timer?.cancel();

    setState(() {
      _hasFinished = true;
      _usedSeconds = totalDurationSeconds;
    });

    // 과일 상태 화면으로 이동
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          settings: RouteSettings(
            arguments: {
              'title': _missionTitle,
              'limitSeconds': totalDurationSeconds,
            },
          ),
          builder: (context) => FruitStatusScreen(
            fruit: widget.fruit,
          ),
        ),
      );
    });
  }

  // 일시정지 및 재시작
  Future<void> _togglePause() async {
    if (!_isStarted || _hasFinished) {
      return;
    }

    if (_isPaused) {
      // 다시 시작
      setState(() {
        _isPaused = false;

        // 새로운 측정 시작 시각 설정
        _usageStartTime =
            DateTime.now().millisecondsSinceEpoch;
      });

      _timer?.cancel();

      _timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) {
          _loadUsageTime();
        },
      );

      _loadUsageTime();
    } else {
      // 일시정지 전에 마지막 사용 시간 조회
      final startTime = _usageStartTime;

      if (startTime != null) {
        final usageTime = await UsageService.getUsageTimeSince(
          startTime,
        );

        if (!mounted) return;

        if (usageTime != null) {
          _totalUsedMilliseconds =
              _pausedUsedMilliseconds + usageTime;

          _usedSeconds = _totalUsedMilliseconds ~/ 1000;
        }
      }

      if (!mounted) return;

      _timer?.cancel();

      setState(() {
        _isPaused = true;

        // 지금까지 사용한 시간을 저장
        _pausedUsedMilliseconds = _totalUsedMilliseconds;
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _missionController.dispose();

    super.dispose();
  }

  // 미션 이름 입력 카드
  Widget _buildMissionCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0xFF43A3E2),
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.flag_rounded,
                color: Color(0xFF29AEEF),
                size: 23,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'MY MISSION',
                  style: TextStyle(
                    color: Color(0xFF29AEEF),
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE1F4FF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  limitTimeText,
                  style: const TextStyle(
                    color: Color(0xFF29AEEF),
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (!_isStarted)
            TextField(
              controller: _missionController,
              maxLength: 20,
              maxLines: 1,
              textInputAction: TextInputAction.done,
              cursorColor: const Color(0xFF29AEEF),
              onSubmitted: (_) {
                FocusScope.of(context).unfocus();
              },
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF444444),
              ),
              decoration: InputDecoration(
                hintText: '미션 이름을 입력해 주세요',
                hintStyle: const TextStyle(
                  fontSize: 15,
                  color: Color(0xFF9BBBCF),
                  fontWeight: FontWeight.w500,
                ),
                filled: true,
                fillColor: const Color(0xFFF1F9FF),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                counterStyle: const TextStyle(
                  color: Color(0xFF9BBBCF),
                  fontSize: 11,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: const BorderSide(
                    color: Color(0xFFD7EFFF),
                    width: 1.5,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: const BorderSide(
                    color: Color(0xFF29AEEF),
                    width: 2,
                  ),
                ),
              ),
            ),

          if (_isStarted)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F9FF),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Text(
                _missionTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF299BF2),
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // 상단 진행 바
  Widget _buildProgressBar() {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 38,
            padding: const EdgeInsets.all(4),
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
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: remainingProgress,
                  heightFactor: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF8DE855),
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),

        // 일시정지 버튼
        GestureDetector(
          onTap: _isStarted ? _togglePause : null,
          child: Opacity(
            opacity: !_isStarted
                ? 0.4
                : _isPaused
                    ? 0.6
                    : 1,
            child: Image.asset(
              'assets/images/pause_button.png',
              width: 50,
              height: 50,
              fit: BoxFit.contain,
            ),
          ),
        ),
      ],
    );
  }

  // 고양이 시계
  Widget _buildCatClock() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 380,
        ),
        child: AspectRatio(
          aspectRatio: 1,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/images/cat_clock.png',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),

              FractionallySizedBox(
                widthFactor: 0.70,
                heightFactor: 0.70,
                child: CustomPaint(
                  painter: OrangeClockProgressPainter(
                    progress: elapsedProgress,
                  ),
                ),
              ),

              FractionallySizedBox(
                widthFactor: 0.265,
                heightFactor: 0.265,
                child: Image.asset(
                  'assets/images/cat_clock_face.png',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 현재 시간 및 남은 시간 카드
  Widget _buildTimeCard() {
    return Container(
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
    );
  }

  // 미션 시작 버튼
  Widget _buildStartButton() {
    return Container(
      width: 260,
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0xFF1991D5),
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: _startMission,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF29AEEF),
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
        child: const Text(
          'START',
          style: TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: GestureDetector(
        onTap: () {
          FocusScope.of(context).unfocus();
        },
        child: Container(
          width: double.infinity,
          height: double.infinity,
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
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 16,
              ),
              child: Column(
                children: [
                  _buildProgressBar(),

                  const SizedBox(height: 20),

                  _buildMissionCard(),

                  const SizedBox(height: 8),

                  _buildCatClock(),

                  const SizedBox(height: 8),

                  _buildTimeCard(),

                  const SizedBox(height: 24),

                  if (!_isStarted)
                    _buildStartButton(),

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

// 고양이 시계 주황색 진행 영역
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