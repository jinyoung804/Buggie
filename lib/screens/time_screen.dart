import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import '../widgets/buggie_menu.dart';
import '../models/fruit.dart';
import '../services/fruit_service.dart';
import 'fruit_status_screen.dart';

class TimerScreen extends StatefulWidget {
  final Fruit fruit;
  final Map<String, dynamic>? restoredData;

  const TimerScreen({
    super.key,
    required this.fruit,
    this.restoredData,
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

  final FirebaseService _firebaseService = FirebaseService();

  // 미션 이름 입력 컨트롤러
  final TextEditingController _missionController =
  TextEditingController();

  // 사용자가 입력한 미션 이름
  String _missionTitle = '';

  Timer? _timer;

  late DateTime _endTime;
  late Duration _remainingDuration;

  bool _isStarted = false;
  bool _isPaused = false;
  bool _hasFinished = false;
  bool _busy = false;
  bool _completed = false;
  bool _navigating = false;
  bool _finishFailed = false;

  void _notice(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  DateTime? _date(dynamic value) {
    if (value is Timestamp) return value.toDate();
    return value is DateTime ? value : null;
  }

  void _back() {
    if (_busy || _hasFinished) {
      _notice('저장 결과를 확인해 주세요.');
    } else if (_isStarted) {
      _notice('진행 중인 미션은 완료 후 과일을 바꿀 수 있어요.');
    } else if (Navigator.canPop(context)) {
      Navigator.maybePop(context);
    } else {
      Navigator.pushReplacementNamed(context, '/fruit-selection');
    }
  }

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

  // 남은 시간 비율
  double get remainingProgress {
    if (totalDurationSeconds <= 0) {
      return 0;
    }

    return (_remainingDuration.inMilliseconds /
        (totalDurationSeconds * 1000))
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
    final totalSeconds =
    (_remainingDuration.inMicroseconds /
        Duration.microsecondsPerSecond)
        .ceil();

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

    _remainingDuration = Duration(
      seconds: totalDurationSeconds,
    );

    final data = widget.restoredData;
    final start = _date(data?['startTime']);
    if (data != null && start != null) {
      final paused = _date(data['pausedAt']);
      final now = DateTime.now();
      final offset = (data['totalPausedSeconds'] as num?)?.toInt() ?? 0;
      final elapsed = (paused ?? now).difference(start) - Duration(seconds: offset);
      final limit = _remainingDuration;
      final left = limit - elapsed;
      _remainingDuration = left.isNegative ? Duration.zero : (left > limit ? limit : left);
      _isStarted = true;
      _isPaused = paused != null && _remainingDuration > Duration.zero;
      _missionTitle = data['missionTitle'] as String? ?? '핸드폰 $limitTimeText만 보기';
      _endTime = now.add(_remainingDuration);
    }

    // 현재 시각 갱신
    // START 버튼을 누르기 전에는 카운트다운하지 않음
    _timer = Timer.periodic(
      const Duration(seconds: 1),
          (_) {
        _updateTimer();
      },
    );
  }

  // 미션 시작
  Future<void> _runAction(Future<void> Function() action) async {
    if (_busy || _hasFinished) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      _notice('타이머 변경을 저장하지 못했어요.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startMission() async {
    if (_isStarted || _hasFinished) {
      return;
    }

    // 키보드 닫기
    FocusScope.of(context).unfocus();

    // 테스트 모드일 때는 테스트 시간 기준(초 -> 분 올림), 아니면 과일 제한 시간
    final int effectiveLimitMinutes = useTestTimer
        ? (testTimerSeconds / 60).ceil()
        : widget.fruit.limitMinutes;

    final bool isStartedSaved = await _firebaseService.saveTimerStart(
      fruitId: widget.fruit.id,
      limitMinutes: effectiveLimitMinutes,
    );

    if (!mounted) return;

    if (!isStartedSaved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('타이머 시작 저장에 실패했습니다. 다시 시도해 주세요.'),
        ),
      );
      return;
    }

    final inputTitle = _missionController.text.trim();

    setState(() {
      // 미션 이름 미입력 시 자동 생성
      _missionTitle = inputTitle.isEmpty
          ? '핸드폰 $limitTimeText만 보기'
          : inputTitle;

      _isStarted = true;
      _isPaused = false;

      _remainingDuration = Duration(
        seconds: totalDurationSeconds,
      );

      _endTime = DateTime.now().add(
        _remainingDuration,
      );
    });

    // START 버튼을 누른 시점을 기준으로 타이머 재설정
    _timer?.cancel();

    _timer = Timer.periodic(
      const Duration(seconds: 1),
          (_) {
        _updateTimer();
      },
    );
  }

  // 타이머 갱신
  void _updateTimer() {
    if (!mounted || _hasFinished) {
      return;
    }

    // 시작 전 또는 일시정지 상태
    // 현재 휴대폰 시각만 갱신
    if (!_isStarted || _isPaused || _busy) {
      setState(() {});
      return;
    }

    final difference = _endTime.difference(
      DateTime.now(),
    );

    if (difference <= Duration.zero) {
      _finishTimer();
      return;
    }

    setState(() {
      _remainingDuration = difference;
    });
  }

  // 타이머 종료
  Future<void> _finishTimer() async {
    if (_hasFinished || !mounted) {
      return;
    }

    _timer?.cancel();

    setState(() {
      _hasFinished = true;
      _remainingDuration = Duration.zero;
    });

    await _saveFinish();
  }

  Future<void> _saveFinish() async {
    setState(() => _finishFailed = false);
    try {
      final dynamic ok = await _firebaseService.stopTimer();
      if (ok == false) throw StateError('stopTimer');
      if (!mounted) return;
      setState(() => _completed = true);
    } catch (_) {
      if (mounted) setState(() => _finishFailed = true);
    }
  }

  // 일시정지 및 재시작
  Future<void> _togglePause() async {
    if (!_isStarted || _hasFinished) {
      return;
    }

    if (_isPaused) {
      // 재시작
      if (await _firebaseService.resumeTimer() == false) {
        _notice('재시작하지 못했어요.');
        return;
      }
      if (!mounted) return;

      _endTime = DateTime.now().add(
        _remainingDuration,
      );

      setState(() {
        _isPaused = false;
      });

      _timer?.cancel();

      _timer = Timer.periodic(
        const Duration(seconds: 1),
            (_) {
          _updateTimer();
        },
      );
    } else {
      // 일시정지
      final difference = _endTime.difference(
        DateTime.now(),
      );

      if (difference <= Duration.zero) {
        _finishTimer();
        return;
      }

      if (await _firebaseService.pauseTimer() == false) {
        _notice('일시정지하지 못했어요.');
        return;
      }
      if (!mounted) return;

      setState(() {
        _remainingDuration = difference;
        _isPaused = true;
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

              // 설정된 제한 시간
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

          // 타이머 시작 전 미션 이름 입력란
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
                contentPadding:
                const EdgeInsets.symmetric(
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

          // 타이머 시작 후 미션 이름 표시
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
                      borderRadius:
                      BorderRadius.circular(16),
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
          onTap: _isStarted ? () => _runAction(_togglePause) : null,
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
              // 기존 고양이 시계 이미지
              Positioned.fill(
                child: Image.asset(
                  'assets/images/cat_clock.png',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),

              // 주황색 시간 진행 영역
              FractionallySizedBox(
                widthFactor: 0.70,
                heightFactor: 0.70,
                child: CustomPaint(
                  painter: OrangeClockProgressPainter(
                    progress: elapsedProgress,
                  ),
                ),
              ),

              // 고양이 얼굴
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

  // 현재 시각 및 남은 시간 카드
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

          // 현재 휴대폰 시각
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

          // 일시정지 상태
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

          // 테스트 모드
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
        onPressed: _busy ? null : () => _runAction(_startMission),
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
    // 다른 메뉴가 열려 있을 때는 해당 화면을 덮어쓰지 않는다.
    if (_completed) {
      if (ModalRoute.of(context)?.isCurrent == true) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _navigating || ModalRoute.of(context)?.isCurrent != true) return;
          _navigating = true;
          Navigator.pushReplacement(context, MaterialPageRoute<void>(
            settings: RouteSettings(arguments: {
              'title': _missionTitle,
              'limitSeconds': totalDurationSeconds,
            }),
            builder: (_) => FruitStatusScreen(fruit: widget.fruit),
          ));
        });
      }
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final locked = _busy || _isStarted || _hasFinished;
    return PopScope<Object?>(
      canPop: !locked && Navigator.canPop(context),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && ModalRoute.of(context)?.isCurrent == true) _back();
      },
      child: Scaffold(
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
                    // 상단 진행 바
                    Row(children: [
                      IconButton(
                        tooltip: '뒤로가기',
                        onPressed: _back,
                        icon: const CircleAvatar(
                          radius: 16,
                          backgroundColor: Color(0xFF29AEEF),
                          child: Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                        ),
                      ),
                      Expanded(child: _buildProgressBar()),
                      const BuggieMenu(color: Colors.white),
                    ]),
                    if (_finishFailed)
                      TextButton(
                        onPressed: _saveFinish,
                        child: const Text('종료 저장 실패 · 다시 시도'),
                      ),

                    const SizedBox(height: 20),

                    // 미션 이름
                    _buildMissionCard(),

                    const SizedBox(height: 8),

                    // 고양이 시계
                    _buildCatClock(),

                    const SizedBox(height: 8),

                    // 현재 시간 카드
                    _buildTimeCard(),

                    const SizedBox(height: 24),

                    // 시작 전에는 START 버튼 표시
                    if (!_isStarted)
                      _buildStartButton(),

                    const SizedBox(height: 20),
                  ],
                ),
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
