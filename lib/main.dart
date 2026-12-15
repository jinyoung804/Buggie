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
import 'screens/onboarding_screen.dart';
import 'screens/fruit_status_screen.dart';
import 'screens/eating_status_screen.dart';
import 'screens/damaged_status_screen.dart';
import 'screens/quest_inventory_screen.dart';
import 'screens/login_screen.dart';
import 'screens/select_fruit_screen.dart';
import 'screens/time_screen.dart';

// 0 일반 실행, 1~3 과일 상태, 4 예시 미션, 5 가이드 미리보기
const int previewStage = 0;
const String previewFruitId = 'blueberry';
const int testPollution = 95;
const bool skipLoginForDevelopment = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase 초기화
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Google Sign-In 7.x 초기화 (추가)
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
          return FruitStatusScreen(fruit: fruit);
        case 2:
          return EatingStatusScreen(fruit: fruit, pollution: testPollution);
        case 3:
          return DamagedStatusScreen(fruit: fruit);
        case 4:
          return QuestInventoryScreen.preview();
        case 5:
          return Builder(builder: (context) => OnboardingScreen(
            onComplete: () => Navigator.pushReplacementNamed(
              context, '/fruit-selection',
            ),
          ));
      }
      if (skipLoginForDevelopment) return const SelectFruitScreen();
    }
    return const LoginScreen();
  }
}

const _loading = Scaffold(
  backgroundColor: Color(0xFFD9F1FF),
  body: Center(child: CircularProgressIndicator()),
);

Widget _retry(String message, VoidCallback reload) => Scaffold(
  backgroundColor: const Color(0xFFD9F1FF),
  body: Center(child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(message),
      const SizedBox(height: 16),
      FilledButton(onPressed: reload, child: const Text('다시 시도')),
    ],
  )),
);

class _AuthSessionScreen extends StatelessWidget {
  const _AuthSessionScreen();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return _loading;
        final user = snapshot.data;
        if (user == null) return const LoginScreen();
        return _GuideGate(key: ValueKey(user.uid), uid: user.uid);
      },
    );
  }
}

class _GuideGate extends StatefulWidget {
  final String uid;
  const _GuideGate({required super.key, required this.uid});

  @override
  State<_GuideGate> createState() => _GuideGateState();
}

class _GuideGateState extends State<_GuideGate> {
  late Future<bool> _check;
  bool _saving = false;
  bool _done = false;

  DocumentReference<Map<String, dynamic>> get _user =>
      FirebaseFirestore.instance.collection('users').doc(widget.uid);

  @override
  void initState() {
    super.initState();
    _check = _read();
  }

  Future<bool> _read() async {
    final doc = await _user.get().timeout(const Duration(seconds: 12));
    return doc.data()?['onboardingCompleted'] == true;
  }

  Future<void> _complete() async {
    if (_saving || _done || FirebaseAuth.instance.currentUser?.uid != widget.uid) return;
    setState(() => _saving = true);
    try {
      await _user.set(
        {'onboardingCompleted': true},
        SetOptions(merge: true),
      ).timeout(const Duration(seconds: 12));
      if (mounted) setState(() => _done = true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('가이드 완료를 저장하지 못했어요. 다시 눌러 주세요.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _check,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return _loading;
        if (snapshot.hasError) {
          return _retry('가이드 정보를 불러오지 못했어요.',
                  () => setState(() => _check = _read()));
        }
        if (_done || snapshot.data == true) return const _RestoreSessionScreen();
        return Stack(fit: StackFit.expand, children: [
          OnboardingScreen(onComplete: _complete),
          if (_saving) ...[
            const ModalBarrier(dismissible: false, color: Colors.black26),
            const Center(child: CircularProgressIndicator()),
          ],
        ]);
      },
    );
  }
}

class _RestoreSessionScreen extends StatefulWidget {
  const _RestoreSessionScreen();

  @override
  State<_RestoreSessionScreen> createState() => _RestoreSessionScreenState();
}

class _RestoreSessionScreenState extends State<_RestoreSessionScreen> {
  final firebaseService = fruit_db.FirebaseService();

  late Future<Widget> _screenFuture;

  @override
  void initState() {
    super.initState();
    _screenFuture = _resolveInitialScreen();
  }

  // 저장된 과일 ID로 과일 찾기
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
    if (!mounted || uid == null || FirebaseAuth.instance.currentUser?.uid != uid) {
      return const LoginScreen();
    }

    // 1. 저장된 과일 데이터가 없으면 과일 선택 화면으로 이동
    if (data == null || data['fruitId'] == null) {
      return const SelectFruitScreen();
    }

    final Fruit savedFruit = _findFruitById(data['fruitId'] as String?);
    final bool isTimerRunning = data['isTimerRunning'] == true;
    final Timestamp? pausedAt = data['pausedAt'] as Timestamp?;
    final Timestamp? startTime = data['startTime'] as Timestamp?;
    final int totalPausedSeconds =
        (data['totalPausedSeconds'] as num?)?.toInt() ?? 0;

    // DB에 저장된 제한 시간(분) 우선 사용, 없으면 과일 기본 제한 시간
    final int limitMinutes =
        (data['limitMinutes'] as num?)?.toInt() ?? savedFruit.limitMinutes;
    final int limitSeconds =
        (data['limitSeconds'] as num?)?.toInt() ?? limitMinutes * 60;

    // 2. 타이머가 진행 중이거나 일시정지 상태인 경우
    if (isTimerRunning || pausedAt != null) {
      if (startTime != null) {
        final DateTime endPoint =
        pausedAt != null ? pausedAt.toDate() : DateTime.now();
        final int elapsedSeconds = endPoint
            .difference(startTime.toDate())
            .inSeconds -
            totalPausedSeconds;

        // 제한 시간을 초과(실패)했다면 계산된 오염도에 맞춰 즉시 과일 상태 화면으로 내보냄
        if (elapsedSeconds > limitSeconds) {
          final status = firebaseService.calculateFruitStatus(
            totalElapsedSeconds: elapsedSeconds,
            limitSeconds: limitSeconds,
          );

          final String stateName = status['stateName'] as String;
          final int pollution = status['pollution'] as int;
          final double damageProgress = (status['damageProgress'] as num).toDouble();

          await firebaseService.stopTimer();
          if (!mounted || FirebaseAuth.instance.currentUser?.uid != uid) {
            return const LoginScreen();
          }
          await firebaseService.updateFruitState(
            fruitState: stateName,
            damageProgress: damageProgress,
          );

          if (stateName == 'healthy') {
            return FruitStatusScreen(fruit: savedFruit);
          }
          if (stateName == 'damaged') {
            return DamagedStatusScreen(fruit: savedFruit);
          }
          return EatingStatusScreen(
            fruit: savedFruit,
            pollution: pollution,
          );
        }
      }

      // 제한 시간 이내라면 타이머 화면으로 복구
      return TimerScreen(
        fruit: savedFruit,
        restoredData: Map<String, dynamic>.from(data as Map),
      );
    }

    // 3. 이미 종료된 상태라면 저장된 마지막 과일 상태 화면으로 복구
    if (startTime != null) {
      final String fruitState = (data['fruitState'] as String?) ?? 'healthy';
      final double damageProgress =
          (data['damageProgress'] as num?)?.toDouble() ?? 0.0;
      final int pollutionPercent =
      (damageProgress * 100).round().clamp(0, 100).toInt();

      switch (fruitState) {
        case 'damaged':
          return DamagedStatusScreen(fruit: savedFruit);
        case 'eating':
          return EatingStatusScreen(
            fruit: savedFruit,
            pollution: pollutionPercent,
          );
        case 'healthy':
        default:
          return FruitStatusScreen(fruit: savedFruit);
      }
    }

    // 신규 회원 또는 타이머를 시작하지 않은 사용자
    return const SelectFruitScreen();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Widget>(
      future: _screenFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return _loading;
        if (snapshot.hasError) {
          return _retry('과일 정보를 불러오지 못했어요.',
                  () => setState(() => _screenFuture = _resolveInitialScreen()));
        }
        return snapshot.data ?? const SelectFruitScreen();
      },
    );
  }
}
