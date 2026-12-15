import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../widgets/buggie_menu.dart';
import '../models/fruit.dart';
import '../services/fruit_service.dart';
import '../services/usage_service.dart';
import 'fruit_status_screen.dart';

class TimerScreen extends StatefulWidget {
  final Fruit fruit;
  final Map<String, dynamic>? restoredData;

  const TimerScreen({super.key, required this.fruit, this.restoredData});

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
  DateTime? _missionEndedAt;
  bool _savingFinish = false;

  Timer? _timer;
  Timer? _clock;
  String _startLabel = 'START';
  bool _usageError = false;
  Future<dynamic>? _pendingStart;

  Future<bool> _checkAccess() async {
    final allowed = await UsageService.checkUsagePermission().timeout(
      const Duration(seconds: 5),
    );
    if (!mounted || allowed) return mounted && allowed;
    final open = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('사용 정보 접근 권한'),
        content: const Text(
          '사용 시간을 측정하려면 설정에서 Buggie의 사용 정보 접근을 허용해 주세요. 돌아온 뒤 START를 다시 눌러 주세요.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('설정 열기'),
          ),
        ],
      ),
    );
    if (mounted && open == true) await UsageService.requestUsagePermission();
    return false;
  }

  int? _usageStartTime;
  int _pausedUsedMilliseconds = 0;
  int _usedSeconds = 0;
  int _totalUsedMilliseconds = 0;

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

    return Duration(seconds: remaining.clamp(0, totalDurationSeconds).toInt());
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

  // 한국 시각
  String get currentClockTime {
    final now = DateTime.now().toUtc().add(const Duration(hours: 9));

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
    var lastClock = currentClockTime;
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      final time = currentClockTime;
      if (mounted && time != lastClock) setState(() => lastClock = time);
    });
    final data = widget.restoredData;
    final start = _date(data?['startTime']);
    if (data == null || start == null) return;

    final paused = _date(data['pausedAt']);
    final offset = (data['totalPausedSeconds'] as num?)?.toInt() ?? 0;
    _isStarted = true;
    _isPaused = paused != null;
    _missionStartedAt = start;

    final savedName =
        (data['missionName'] as String?)?.trim() ??
        (data['missionTitle'] as String?)?.trim() ??
        '';

    _missionTitle = savedName.isEmpty ? '핸드폰 $limitTimeText만 보기' : savedName;

    _missionController.text = _missionTitle;
    // 이전 데이터에는 일시정지 전의 실제 사용량이 없어서 경과 시간으로 추정.
    final activeStart = start.add(Duration(seconds: offset));
    if (paused != null) {
      final elapsed = paused.difference(activeStart).inMilliseconds;
      _pausedUsedMilliseconds = elapsed
          .clamp(0, totalDurationSeconds * 1000)
          .toInt();
      _totalUsedMilliseconds = _pausedUsedMilliseconds;
      _usedSeconds = _totalUsedMilliseconds ~/ 1000;
    } else {
      _usageStartTime = activeStart.millisecondsSinceEpoch;
      _startPolling();
    }
  }

  // 미션 시작
  Future<void> _runAction(Future<void> Function() action) async {
    if (_busy || _hasFinished) return;
    setState(() => _busy = true);
    try {
      await action();
    } on TimeoutException {
      _notice(
        _pendingStart != null
            ? '시작 저장 응답이 늦어요. 연결 확인 후 START로 저장 결과를 다시 확인해 주세요.'
            : '요청 시간이 초과됐어요. 다시 시도해 주세요.',
      );
    } catch (e) {
      debugPrint('[TimerScreen] $_startLabel: $e');
      _notice('타이머 요청에 실패했어요. 실행 로그를 확인해 주세요.');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _startLabel = 'START';
        });
        if (_isStarted && !_isPaused && !_hasFinished) _loadUsageTime();
      }
    }
  }

  Future<void> _startMission() async {
    if (_isStarted || _hasFinished) {
      return;
    }

    // 키보드 닫기
    FocusScope.of(context).unfocus();

    debugPrint('[TimerScreen] START');
    setState(() => _startLabel = '권한 확인 중');
    final allowed = await _checkAccess();
    if (!mounted || !allowed) return;
    if (_firebaseService.getCurrentUserUid() == null) {
      _notice('로그인 후 다시 시작해 주세요.');
      return;
    }
    setState(() => _startLabel = '저장 중');
    debugPrint('[TimerScreen] saveTimerStart 요청');
    final inputTitle = _missionController.text.trim();
    final finalTitle = inputTitle.isEmpty
        ? '핸드폰 $limitTimeText만 보기'
        : inputTitle;

    // 테스트 모드일 때는 테스트 시간 기준(초 -> 분 올림), 아니면 과일 제한 시간
    final int effectiveLimitMinutes = useTestTimer
        ? (testTimerSeconds / 60).ceil()
        : widget.fruit.limitMinutes;

    // 시간 초과 후에는 기존 쓰기의 결과를 확인해 중복 시작을 막는다.
    _pendingStart ??= _firebaseService.saveTimerStart(
      fruitId: widget.fruit.id,
      limitMinutes: effectiveLimitMinutes,
      missionName: finalTitle,
      limitSeconds: totalDurationSeconds,
    );
    final bool isStartedSaved =
        await _pendingStart!.timeout(const Duration(seconds: 10)) == true;
    _pendingStart = null;
    debugPrint('[TimerScreen] saveTimerStart: $isStartedSaved');

    if (!mounted) return;

    if (!isStartedSaved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('타이머 시작 저장에 실패했습니다. 다시 시도해 주세요.')),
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

    _startPolling();
  }

  void _startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _loadUsageTime(),
    );
    _loadUsageTime();
  }

  // 실제 스마트폰 사용 시간 가져오기
  Future<void> _loadUsageTime() async {
    if (!_isStarted ||
        _isPaused ||
        _hasFinished ||
        _busy ||
        _isLoadingUsageTime) {
      return;
    }

    final startTime = _usageStartTime;

    if (startTime == null) {
      return;
    }

    _isLoadingUsageTime = true;

    try {
      final usageTime = await UsageService.getUsageTimeSince(
        startTime,
      ).timeout(const Duration(seconds: 4));

      if (!mounted ||
          _busy ||
          _isPaused ||
          _hasFinished ||
          startTime != _usageStartTime) {
        return;
      }

      if (_usageError != (usageTime == null)) {
        setState(() => _usageError = usageTime == null);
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
    } catch (e) {
      if (mounted && !_usageError) {
        debugPrint('[TimerScreen] 사용 시간 조회 실패: $e');
        setState(() => _usageError = true);
      }
    } finally {
      _isLoadingUsageTime = false;
    }
  }

  // 타이머 종료 후 기록 저장 및 1단계 화면(FruitStatusScreen)으로 이동
  Future<void> _finishTimer(int totalMilliseconds) async {
    if (_hasFinished || !mounted) return;

    _timer?.cancel();

    setState(() {
      _hasFinished = true;
      _usedSeconds = totalDurationSeconds;
      _totalUsedMilliseconds = totalMilliseconds;
      _missionEndedAt = DateTime.now();
    });

    await _saveFinish();
  }

  Future<void> _saveFinish() async {
    if (!mounted || _savingFinish || _completed) return;

    _savingFinish = true;

    setState(() {
      _finishFailed = false;
    });

    try {
      final actualSeconds = _totalUsedMilliseconds ~/ 1000;

      final isSuccess = actualSeconds <= totalDurationSeconds;

      final effectiveLimitMinutes = (totalDurationSeconds / 60).ceil();

      final endTime = _missionEndedAt ?? DateTime.now();

      final startTime =
          _missionStartedAt ??
          endTime.subtract(Duration(seconds: actualSeconds));

      final title = _missionTitle.trim().isEmpty
          ? '이름 없는 미션'
          : _missionTitle.trim();

      final status = _firebaseService.calculateFruitStatus(
        totalElapsedSeconds: actualSeconds,
        limitSeconds: totalDurationSeconds,
      );

      final progress = (status['damageProgress'] as num).toDouble();

      final saved = await _firebaseService
          .saveMissionRecord(
            missionName: title,
            fruitId: widget.fruit.id,
            limitMinutes: effectiveLimitMinutes,
            limitSeconds: totalDurationSeconds,
            actualSeconds: actualSeconds,
            isSuccess: isSuccess,
            damageProgress: progress,
            startTime: startTime,
            endTime: endTime,
            finishTimer: true,
            usedMilliseconds: _totalUsedMilliseconds,
          )
          .timeout(const Duration(seconds: 10));

      if (!saved) {
        throw StateError('미션 기록 저장 실패');
      }

      if (!mounted) return;

      setState(() {
        _completed = true;
      });
    } catch (e) {
      debugPrint('[TimerScreen] 미션 저장 오류: $e');

      if (mounted) {
        setState(() {
          _finishFailed = true;
        });

        _notice('미션 저장에 실패했어요. 다시 시도해 주세요.');
      }
    } finally {
      _savingFinish = false;
    }
  }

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

      setState(() {
        _isPaused = false;
        _usageStartTime = DateTime.now().millisecondsSinceEpoch;
      });

      _startPolling();
    } else {
      // 저장에 실패하면 기존 측정을 계속한다.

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

      if (_hasFinished) return;
      if (await _firebaseService.pauseTimer() == false) {
        _notice('일시정지하지 못했어요.');
        return;
      }
      if (!mounted) return;

      setState(() {
        _timer?.cancel();
        _isPaused = true;
        _pausedUsedMilliseconds = _totalUsedMilliseconds;
        _usedSeconds = totalSeconds;
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clock?.cancel();
    _missionController.dispose();
    super.dispose();
  }

  // 미션 이름 입력 카드
  Widget _buildMissionCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(color: Color(0xFF43A3E2), offset: Offset(0, 6)),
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

          // 타이머 시작 후 미션 이름 표시
          if (_isStarted)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                BoxShadow(color: Color(0xFF1D7CBD), offset: Offset(0, 4)),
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
        constraints: const BoxConstraints(maxWidth: 380),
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
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: const [
          BoxShadow(color: Color(0xFF43A3E2), offset: Offset(0, 8)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.access_time, color: Color(0xFF51C0FF), size: 15),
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
  Widget _buildStartButton() {
    return Container(
      width: 260,
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(color: Color(0xFF1991D5), offset: Offset(0, 6)),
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
        child: Text(
          _startLabel,
          style: const TextStyle(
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
          if (!mounted ||
              _navigating ||
              ModalRoute.of(context)?.isCurrent != true)
            return;
          _navigating = true;
          Navigator.pushReplacement(
            context,
            MaterialPageRoute<void>(
              settings: RouteSettings(
                arguments: {
                  'title': _missionTitle,
                  'limitSeconds': totalDurationSeconds,
                },
              ),
              builder: (_) => FruitStatusScreen(
                fruit: widget.fruit,
                initialUsedMilliseconds: _totalUsedMilliseconds,
                limitSeconds: totalDurationSeconds,
              ),
            ),
          );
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
                image: AssetImage('assets/images/time_screen_background.png'),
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
                    Row(
                      children: [
                        IconButton(
                          tooltip: '뒤로가기',
                          onPressed: _back,
                          icon: const CircleAvatar(
                            radius: 16,
                            backgroundColor: Color(0xFF29AEEF),
                            child: Icon(
                              Icons.arrow_back_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                        Expanded(child: _buildProgressBar()),
                        const BuggieMenu(color: Colors.white),
                      ],
                    ),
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
                    if (_isStarted && !_isPaused && !_hasFinished)
                      Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: _usageError
                            ? TextButton(
                                onPressed: UsageService.requestUsagePermission,
                                child: const Text('사용 시간 조회 실패 · 접근 설정 열기'),
                              )
                            : const Text('스마트폰 사용 시간 측정 중'),
                      ),

                    const SizedBox(height: 24),

                    // 시작 전에는 START 버튼 표시
                    if (!_isStarted) _buildStartButton(),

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

  OrangeClockProgressPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFFC076)
      ..style = PaintingStyle.fill;

    final center = Offset(size.width / 2, size.height / 2);

    final radius = size.width / 2;

    const startAngle = -pi / 2;

    final sweepAngle = 2 * pi * progress.clamp(0.0, 1.0);

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      true,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant OrangeClockProgressPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
