import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'firebase_options.dart';
import 'models/fruit.dart';
import 'data/fruit_catalog.dart';

import 'services/fruit_service.dart' as fruit_db;
import 'services/overlay_service.dart';

import 'screens/onboarding_screen.dart';
import 'screens/fruit_status_screen.dart';
import 'screens/eating_status_screen.dart';
import 'screens/damaged_status_screen.dart';
import 'screens/quest_inventory_screen.dart';
import 'screens/login_screen.dart';
import 'screens/select_fruit_screen.dart';
import 'screens/time_screen.dart';

// 개발용 화면 설정
// 0 : 일반 실행
// 1 : 건강한 과일
// 2 : 갉아 먹히는 과일
// 3 : 썩은 과일
// 4 : 미션 현황
// 5 : 가이드북

const int previewStage = 0;

const String previewFruitId = 'blueberry';

const int testPollution = 95;

const bool skipLoginForDevelopment = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 구글 로그인 초기화
  await GoogleSignIn.instance.initialize();

  runApp(const BuggieApp());
}

class BuggieApp extends StatelessWidget {
  const BuggieApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,

      home: _getHomeScreen(),

      routes: {
        '/session': (_) => const _AuthSessionScreen(),
        '/missions': (_) => const QuestInventoryScreen(),
        '/fruit-selection': (_) => const SelectFruitScreen(),
      },
    );
  }

  Widget _getHomeScreen() {
    if (kDebugMode) {
      final fruit = fruitCatalog.firstWhere(
            (f) => f.id == previewFruitId,
        orElse: () => fruitCatalog.first,
      );

      switch (previewStage) {
        case 1:
          return FruitStatusScreen(
            fruit: fruit,
          );

        case 2:
          return EatingStatusScreen(
            fruit: fruit,
            pollution: testPollution,
          );

        case 3:
          return DamagedStatusScreen(
            fruit: fruit,
          );

        case 4:
          return QuestInventoryScreen.preview();

        case 5:
          return Builder(
            builder: (context) => OnboardingScreen(
              onComplete: () {
                Navigator.pushReplacementNamed(
                  context,
                  '/fruit-selection',
                );
              },
            ),
          );
      }

      if (skipLoginForDevelopment) {
        return const SelectFruitScreen();
      }
    }

    // 앱 실행 시 고양이 첫 화면
    return const LoginScreen();
  }
}

// 공통 로딩 화면
const _loading = Scaffold(
  backgroundColor: Color(0xFFD9F1FF),
  body: Center(
    child: CircularProgressIndicator(),
  ),
);

// 공통 재시도 화면
Widget _retry(
    String message,
    VoidCallback reload,
    ) {
  return Scaffold(
    backgroundColor: const Color(0xFFD9F1FF),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message),

          const SizedBox(height: 16),

          FilledButton(
            onPressed: reload,
            child: const Text('다시 시도'),
          ),
        ],
      ),
    ),
  );
}

// 로그인 상태 확인
class _AuthSessionScreen extends StatelessWidget {
  const _AuthSessionScreen();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),

      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return _loading;
        }

        final user = snapshot.data;

        if (user == null) {
          return const LoginScreen();
        }

        return _GuideGate(
          key: ValueKey(user.uid),
          uid: user.uid,
        );
      },
    );
  }
}

// 최초 로그인 시 가이드북 표시
class _GuideGate extends StatefulWidget {
  final String uid;

  const _GuideGate({
    required super.key,
    required this.uid,
  });

  @override
  State<_GuideGate> createState() =>
      _GuideGateState();
}

class _GuideGateState extends State<_GuideGate> {
  late Future<bool> _check;

  bool _saving = false;
  bool _done = false;

  DocumentReference<Map<String, dynamic>> get _user =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(widget.uid);

  @override
  void initState() {
    super.initState();
    _check = _read();
  }

  Future<bool> _read() async {
    final doc = await _user
        .get()
        .timeout(const Duration(seconds: 12));

    return doc.data()?['onboardingCompleted'] == true;
  }

  // 가이드북 완료 및 건너뛰기
  Future<void> _complete() async {
    if (_saving || _done) return;

    if (FirebaseAuth.instance.currentUser?.uid !=
        widget.uid) {
      return;
    }

    setState(() {
      _saving = true;
    });

    try {
      await _user.set(
        {
          'onboardingCompleted': true,
        },
        SetOptions(merge: true),
      ).timeout(const Duration(seconds: 12));

      if (!mounted) return;

      setState(() {
        _done = true;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _saving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '가이드 완료를 저장하지 못했어요. 다시 눌러 주세요.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _check,

      builder: (context, snapshot) {
        if (snapshot.connectionState !=
            ConnectionState.done) {
          return _loading;
        }

        if (snapshot.hasError) {
          return _retry(
            '가이드 정보를 불러오지 못했어요.',
                () {
              setState(() {
                _check = _read();
              });
            },
          );
        }

        if (_done || snapshot.data == true) {
          return const _RestoreSessionScreen();
        }

        return Stack(
          fit: StackFit.expand,
          children: [
            OnboardingScreen(
              onComplete: _complete,
            ),

            if (_saving) ...[
              const ModalBarrier(
                dismissible: false,
                color: Colors.black26,
              ),

              const Center(
                child: CircularProgressIndicator(),
              ),
            ],
          ],
        );
      },
    );
  }
}

// 기존 과일 및 타이머 상태 복구
class _RestoreSessionScreen extends StatefulWidget {
  const _RestoreSessionScreen();

  @override
  State<_RestoreSessionScreen> createState() =>
      _RestoreSessionScreenState();
}

class _RestoreSessionScreenState
    extends State<_RestoreSessionScreen> {
  final firebaseService = fruit_db.FirebaseService();

  late Future<Widget> _screenFuture;

  @override
  void initState() {
    super.initState();

    _screenFuture = _resolveInitialScreen();
  }

  Fruit _findFruitById(String? fruitId) {
    if (fruitId == null) {
      return fruitCatalog.first;
    }

    return fruitCatalog.firstWhere(
          (fruit) => fruit.id == fruitId,
      orElse: () => fruitCatalog.first,
    );
  }

  Future<Widget> _resolveInitialScreen() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    final data = await firebaseService.getCurrentFruit();

    if (!mounted ||
        uid == null ||
        FirebaseAuth.instance.currentUser?.uid != uid) {
      return const LoginScreen();
    }

    // 저장된 과일이 없는 경우
    if (data == null || data['fruitId'] == null) {
      return const SelectFruitScreen();
    }

    final Fruit savedFruit = _findFruitById(
      data['fruitId'] as String?,
    );

    final bool isTimerRunning =
        data['isTimerRunning'] == true;

    final Timestamp? pausedAt =
    data['pausedAt'] as Timestamp?;

    final Timestamp? startTime =
    data['startTime'] as Timestamp?;

    final int limitMinutes =
        (data['limitMinutes'] as num?)?.toInt() ??
            savedFruit.limitMinutes;

    final int limitSeconds =
        (data['limitSeconds'] as num?)?.toInt() ??
            limitMinutes * 60;

    if (limitSeconds <= 0) {
      return const SelectFruitScreen();
    }

    // 타이머 진행 중 또는 일시정지 상태
    // 실제 사용 시간 측정은 TimerScreen에서 처리
    if (isTimerRunning || pausedAt != null) {
      return TimerScreen(
        fruit: savedFruit,
        restoredData: Map<String, dynamic>.from(
          data as Map,
        ),
      );
    }

    // 타이머 종료 후 기존 상태 복구
    if (startTime != null) {
      if (data['fruitState'] == 'damaged') {
        await OverlayService.hide();

        return DamagedStatusScreen(
          fruit: savedFruit,
        );
      }

      final double progress =
      ((data['damageProgress'] as num?)
          ?.toDouble() ??
          0.0)
          .clamp(0.0, 1.0)
          .toDouble();

      final int usedMs =
          (data['usedMilliseconds'] as num?)
              ?.toInt() ??
              (limitSeconds +
                  (progress *
                      fruit_db.FirebaseService
                          .damageLimitSeconds)
                      .round()) *
                  1000;

      return _statusScreen(
        savedFruit,
        usedMs,
        limitSeconds,
      );
    }

    // 신규 사용자 또는 미션 시작 전
    return const SelectFruitScreen();
  }

  // 오염도에 따른 화면 이동
  Future<Widget> _statusScreen(
      Fruit fruit,
      int usedMs,
      int limitSeconds,
      ) async {
    final status = firebaseService.calculateFruitStatus(
      totalElapsedSeconds: usedMs ~/ 1000,
      limitSeconds: limitSeconds,
    );

    switch (status['stateName']) {
      case 'damaged':
        await OverlayService.hide();

        return DamagedStatusScreen(
          fruit: fruit,
        );

      case 'eating':
        return EatingStatusScreen(
          fruit: fruit,
          pollution: status['pollution'] as int,
          initialUsedMilliseconds: usedMs,
          limitSeconds: limitSeconds,
        );

      case 'healthy':
      default:
        return FruitStatusScreen(
          fruit: fruit,
          initialUsedMilliseconds: usedMs,
          limitSeconds: limitSeconds,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Widget>(
      future: _screenFuture,

      builder: (context, snapshot) {
        if (snapshot.connectionState !=
            ConnectionState.done) {
          return _loading;
        }

        if (snapshot.hasError) {
          return _retry(
            '과일 정보를 불러오지 못했어요.',
                () {
              setState(() {
                _screenFuture = _resolveInitialScreen();
              });
            },
          );
        }

        return snapshot.data ??
            const SelectFruitScreen();
      },
    );
  }
}