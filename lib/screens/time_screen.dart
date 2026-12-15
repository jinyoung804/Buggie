import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/fruit.dart';
import '../services/fruit_service.dart';
import '../services/usage_service.dart';
import 'fruit_status_screen.dart';
import 'quest_inventory_screen.dart';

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
  static const bool useTestTimer = true;
  static const int testTimerSeconds = 30;

  final FirebaseService _firebaseService = FirebaseService();

  // 미션 이름 입력 컨트롤러
  final TextEditingController _missionController = TextEditingController();

  // 사용자가 입력한 미션 이름
  String _missionTitle = '';
  DateTime? _missionStartedAt;

  Timer? _timer;

  int? _usageStartTime;
  int _pausedUsedMilliseconds = 0;
  int _usedSeconds = 0;
  int _totalUsedMilliseconds = 0;

  bool _isStarted = false;
  bool _isPaused = false;
  bool _hasFinished = false;
  bool _isLoadingUsageTime = false;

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
      seconds: remaining.clamp(0, totalDurationSeconds).toInt(),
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
    return (1.0 - remainingProgress).clamp(0.0, 1.0).toDouble();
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
    _restoreSavedMissionState();
  }

  // 앱 재실행 후 복구된 경우 저장된 미션 이름 및 시작 상태 불러오기
  Future<void> _restoreSavedMissionState() async {
    final data = await _firebaseService.getCurrentFruit();
    if (!mounted || data == null) return;

    final map = data as Map<String, dynamic>;
    final savedName = (map['missionName'] as String?) ?? '';
    final Timestamp? startTs = map['startTime'] as Timestamp?;
    final bool isRunning = map['isTimerRunning'] == true;
    final Timestamp? pausedAt = map['pausedAt'] as Timestamp?;

    setState(() {
      if (savedName.isNotEmpty) {
        _missionTitle = savedName;
        _missionController.text = savedName;
      }
      if (startTs != null) {
        _missionStartedAt = startTs.toDate();
      }
      if (isRunning || pausedAt != null) {
        _isStarted = true;
        _isPaused = !isRunning && pausedAt != null;
      }
    });

    if (_isStarted && !_isPaused) {
      _usageStartTime = DateTime.now().millisecondsSinceEpoch;
      _timer?.cancel();
      _timer = Timer.periodic(
        const Duration(seconds: 1),
            (_) => _loadUsageTime(),
      );
      _loadUsageTime();
    }
  }

  // 미션 시작
  Future<void> _startMission() async {
    if (_isStarted || _hasFinished) {
      return;
    }

    // 키보드 닫기
    FocusScope.of(context).unfocus();

    final inputTitle = _missionController.text.trim();
    final finalTitle = inputTitle.isEmpty ? '이름 없는 미션' : inputTitle;

    // 테스트 모드일 때는 테스트 시간 기준(초 -> 분 올림), 아니면 과일 제한 시간
    final int effectiveLimitMinutes = useTestTimer
        ? (testTimerSeconds / 60).ceil()
        : widget.fruit.limitMinutes;

    final bool isStartedSaved = await _firebaseService.saveTimerStart(
      fruitId: widget.fruit.id,
      limitMinutes: effectiveLimitMinutes,
      missionName: finalTitle,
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

    setState(() {
      _missionTitle = finalTitle;
      _missionStartedAt = DateTime.now();
      _isStarted = true;
      _isPaused = false;

      _usageStartTime = DateTime.now().millisecondsSinceEpoch;

      _pausedUsedMilliseconds = 0;
      _totalUsedMilliseconds = 0;
      _usedSeconds = 0;
    });

    _timer?.cancel();

    _timer = Timer.periodic(
      const Duration(seconds: 1),
          (_) {
        _loadUsageTime();
      },
    );

    _loadUsageTime();
  }

  // 실제 스마트폰 사용 시간 가져오기
  Future<void> _loadUsageTime() async {
    if (!_isStarted ||
        _isPaused ||
        _hasFinished ||
        _isLoadingUsageTime) {
      return;
    }

    final startTime = _usageStartTime;

    if (startTime == null) {
      return;
    }

    _isLoadingUsageTime = true;

    try {
      final usageTime = await UsageService.getUsageTimeSince(startTime);

      if (!mounted || _isPaused || _hasFinished) {
        return;
      }

      if (usageTime == null) {
        return;
      }

      final totalMilliseconds = _pausedUsedMilliseconds + usageTime;
      final totalSeconds = totalMilliseconds ~/ 1000;

      // 과일 제한 시간에 도달하면 1단계(FruitStatusScreen)로 이동
      if (totalSeconds >= totalDurationSeconds) {
        await _finishTimer(totalMilliseconds);
        return;
      }

      setState(() {
        _totalUsedMilliseconds = totalMilliseconds;
        _usedSeconds = totalSeconds;
      });
    } finally {
      _isLoadingUsageTime = false;
    }
  }

  // 타이머 종료 후 기록 저장 및 1단계 화면(FruitStatusScreen)으로 이동
  Future<void> _finishTimer(int totalMilliseconds) async {
    if (_hasFinished || !mounted) {
      return;
    }

    _timer?.cancel();

    final int actualSeconds = totalMilliseconds ~/ 1000;
    final bool isSuccess = actualSeconds <= totalDurationSeconds;

    setState(() {
      _hasFinished = true;
      _usedSeconds = totalDurationSeconds;
      _totalUsedMilliseconds = totalMilliseconds;
    });

    try {
      await _firebaseService.stopTimer().timeout(const Duration(seconds: 3));

      final int effectiveLimitMinutes = useTestTimer
          ? (testTimerSeconds / 60).ceil()
          : widget.fruit.limitMinutes;

      final String titleToSave = _missionTitle.isNotEmpty
          ? _missionTitle
          : (_missionController.text.trim().isEmpty
          ? '이름 없는 미션'
          : _missionController.text.trim());

      await _firebaseService
          .saveMissionRecord(
        missionName: titleToSave,
        fruitId: widget.fruit.id,
        limitMinutes: effectiveLimitMinutes,
        limitSeconds: totalDurationSeconds,
        actualSeconds: actualSeconds,
        isSuccess: isSuccess,
        damageProgress: isSuccess ? 0.0 : 1.0,
        startTime: _missionStartedAt ?? DateTime.now(),
        endTime: DateTime.now(),
      )
          .timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('[TimerScreen] 타이머 종료/기록 저장 오류: $e');
    }

    if (!mounted) {
      return;
    }

    await Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => FruitStatusScreen(
          fruit: widget.fruit,
          initialUsedMilliseconds: totalMilliseconds,
          limitSeconds: totalDurationSeconds,
        ),
      ),
    );
  }

  // 일시정지 및 재시작
  Future<void> _togglePause() async {
    if (!_isStarted || _hasFinished) {
      return;
    }

    if (_isPaused) {
      // 재시작
      await _firebaseService.resumeTimer();
      if (!mounted) return;

      setState(() {
        _isPaused = false;
        _usageStartTime = DateTime.now().millisecondsSinceEpoch;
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
      // 타이머 중지
      _timer?.cancel();

      setState(() {
        _isPaused = true;
      });

      final startTime = _usageStartTime;

      if (startTime != null) {
        final usageTime = await UsageService.getUsageTimeSince(startTime);

        if (!mounted) return;

        if (usageTime != null) {
          _totalUsedMilliseconds = _pausedUsedMilliseconds + usageTime;
        }
      }

      if (!mounted) return;

      final totalSeconds = _totalUsedMilliseconds ~/ 1000;

      // 일시정지 시점에 제한 시간을 넘었다면 이동
      if (totalSeconds >= totalDurationSeconds) {
        await _finishTimer(_totalUsedMilliseconds);
        return;
      }

      await _firebaseService.pauseTimer();
      if (!mounted) return;

      setState(() {
        _pausedUsedMilliseconds = _totalUsedMilliseconds;
        _usedSeconds = totalSeconds;
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _missionController.dispose();
    super.dispose();
  }

  // 상단 로고
  Widget _buildHeader(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final topPadding = MediaQuery.of(context).padding.top;
    final barContentHeight = screenHeight / 11;

    return Container(
      width: double.infinity,
      height: topPadding + barContentHeight,
      padding: EdgeInsets.only(top: topPadding),
      color: const Color(0xFF29AEEF),
      child: SizedBox(
        height: barContentHeight,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Transform.scale(
              scale: 2.1,
              child: Image.asset(
                'assets/images/logo.png',
                height: barContentHeight * 0.85,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: IconButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const QuestInventoryScreen(),
                      ),
                    );
                  },
                  icon: const Icon(
                    Icons.menu,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
              ),
            ),
          ],
        ),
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
              const Icon(
                Icons.access_time,
                color: Color(0xFF51C0FF),
                size: 15,
              ),
              const SizedBox(width: 5),
              Text(
                currentClockTime,
                style: const TextStyle(
                  color: Color(0xFF51C0FF),
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            formattedRemainingTime,
            style: const TextStyle(
              color: Color(0xFF2FA2FF),
              fontSize: 42,
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Timer',
            style: TextStyle(
              color: Color(0xFF75C7FF),
              fontSize: 12,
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

  // 미션 이름 입력 / 표시 박스
  Widget _buildMissionInputCard() {
    return Container(
      width: 260,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0xFF43A3E2),
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: _isStarted
          ? Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.flag_rounded,
              color: Color(0xFF29AEEF),
              size: 18,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                _missionTitle.isEmpty ? '이름 없는 미션' : _missionTitle,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF29AEEF),
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      )
          : TextField(
        controller: _missionController,
        textAlign: TextAlign.center,
        maxLength: 30,
        decoration: const InputDecoration(
          hintText: '미션 이름을 입력하세요',
          hintStyle: TextStyle(
            color: Color(0xFF90CAF9),
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          border: InputBorder.none,
          counterText: '',
        ),
        style: const TextStyle(
          color: Color(0xFF1E88E5),
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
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
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        body: Container(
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
          child: Column(
            children: [
              _buildHeader(context),
              Expanded(
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 20,
                    ),
                    child: Column(
                      children: [
                        _buildProgressBar(),
                        const SizedBox(height: 20),
                        _buildCatClock(),
                        const SizedBox(height: 16),
                        _buildTimeCard(),
                        const SizedBox(height: 16),
                        _buildMissionInputCard(),
                        const SizedBox(height: 20),
                        if (!_isStarted) _buildStartButton(),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ],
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

    final sweepAngle = 2 * pi * progress.clamp(0.0, 1.0);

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