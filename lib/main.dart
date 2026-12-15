
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';
import 'data/fruit_catalog.dart';
import 'models/fruit.dart';

import 'services/fruit_service.dart' as fruit_db;
import 'services/overlay_service.dart';

import 'screens/fruit_status_screen.dart';
import 'screens/eating_status_screen.dart';
import 'screens/damaged_status_screen.dart';
import 'screens/quest_inventory_screen.dart';
import 'screens/login_screen.dart';
import 'screens/select_fruit_screen.dart';
import 'screens/time_screen.dart';

// 개발용 화면 설정
// 0 : 일반 실행 (고양이 첫 화면)
// 1 : 건강한 과일 화면
// 2 : 갉아 먹히는 과일 화면
// 3 : 썩은 과일 화면
// 4 : 미션 기록 화면
const int previewStage = 0;

// 개발용 미리보기 과일
const String previewFruitId = 'blueberry';

// 2단계 테스트용 오염도
const int testPollution = 95;

// 개발 중 로그인 건너뛰기
const bool skipLoginForDevelopment = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase 초기화
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const BuggieApp());
}

class BuggieApp extends StatelessWidget {
  const BuggieApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: _getHomeScreen(),

      // 로그인 및 회원가입 성공 후 이동
      routes: {
        '/session': (context) =>
        const _AuthSessionScreen(),
      },
    );
  }

  Widget _getHomeScreen() {
    // 개발 환경에서만 미리보기 허용
    if (kDebugMode) {
      switch (previewStage) {
      // 1단계: 건강한 과일
        case 1:
          return FruitStatusScreen(
            fruit: fruitCatalog.firstWhere(
                  (fruit) => fruit.id == previewFruitId,
            ),
          );

      // 2단계: 갉아 먹히는 과일
        case 2:
          return EatingStatusScreen(
            fruit: fruitCatalog.firstWhere(
                  (fruit) => fruit.id == previewFruitId,
            ),
            pollution: testPollution,
          );

      // 3단계: 썩은 과일
        case 3:
          return DamagedStatusScreen(
            fruit: fruitCatalog.firstWhere(
                  (fruit) => fruit.id == previewFruitId,
            ),
          );

      // 미션 기록 화면
        case 4:
          return QuestInventoryScreen.preview();
      }

      // 개발용 로그인 건너뛰기
      if (skipLoginForDevelopment) {
        return const SelectFruitScreen();
      }
    }

    return const LoginScreen();
  }
}

// Firebase 로그인 상태 확인
class _AuthSessionScreen extends StatelessWidget {
  const _AuthSessionScreen();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // 로그인 상태 확인 중
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Color(0xFFD2EDFF),
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // 로그인된 사용자
        if (snapshot.hasData) {
          return _RestoreSessionScreen(
            key: ValueKey(snapshot.data!.uid),
          );
        }

        // 로그인하지 않았거나 로그아웃한 경우
        return const LoginScreen();
      },
    );
  }
}

// Firestore에 저장된 과일 및 타이머 상태 복구
class _RestoreSessionScreen extends StatefulWidget {
  const _RestoreSessionScreen({super.key});

  @override
  State<_RestoreSessionScreen> createState() =>
      _RestoreSessionScreenState();
}

class _RestoreSessionScreenState
    extends State<_RestoreSessionScreen> {
  final firebaseService =
  fruit_db.FirebaseService();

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
    final data =
    await firebaseService.getCurrentFruit();

    // 저장된 과일이 없으면 과일 선택 화면
    if (data == null || data['fruitId'] == null) {
      return const SelectFruitScreen();
    }

    final Fruit savedFruit =
    _findFruitById(data['fruitId'] as String?);

    final bool isTimerRunning =
        data['isTimerRunning'] == true;

    final Timestamp? pausedAt =
    data['pausedAt'] as Timestamp?;

    final Timestamp? startTime =
    data['startTime'] as Timestamp?;

    final int totalPausedSeconds =
        (data['totalPausedSeconds'] as num?)
            ?.toInt() ??
            0;

    final int limitMinutes =
        (data['limitMinutes'] as num?)?.toInt() ??
            savedFruit.limitMinutes;

    // 저장된 제한 시간(초) 우선 사용
    final int limitSeconds =
        (data['limitSeconds'] as num?)?.toInt() ??
            limitMinutes * 60;

    if (limitSeconds <= 0) {
      return const SelectFruitScreen();
    }

    // 타이머 실행 중 또는 일시정지 상태
    if (isTimerRunning || pausedAt != null) {
      if (startTime != null) {
        final endPoint =
            pausedAt?.toDate() ?? DateTime.now();

        final elapsedSeconds =
            endPoint
                .difference(startTime.toDate())
                .inSeconds -
                totalPausedSeconds;

        // 제한 시간에 도달한 경우
        if (elapsedSeconds >= limitSeconds) {
          final status =
          firebaseService.calculateFruitStatus(
            totalElapsedSeconds: elapsedSeconds,
            limitSeconds: limitSeconds,
          );

          await firebaseService.stopTimer();

          await firebaseService.updateFruitState(
            fruitState: status['stateName'] as String,
            damageProgress:
            status['damageProgress'] as double,
            usedMilliseconds:
            elapsedSeconds * 1000,
            limitSeconds: limitSeconds,
          );

          return _statusScreen(
            savedFruit,
            elapsedSeconds * 1000,
            limitSeconds,
          );
        }
      }

      // 제한 시간 이내면 타이머 화면
      return TimerScreen(
        fruit: savedFruit,
      );
    }

    // 이미 타이머가 종료된 상태
    if (startTime != null) {
      // 이미 썩은 과일 상태이면 그대로 복원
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

      // DB에 저장된 사용 시간 우선 사용
      // 기존 데이터는 오염도를 기준으로 역산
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

    // 타이머를 시작하지 않은 사용자
    return const SelectFruitScreen();
  }

  // 공통 기준으로 현재 과일 화면 결정
  Future<Widget> _statusScreen(
      Fruit fruit,
      int usedMs,
      int limitSeconds,
      ) async {
    final status =
    firebaseService.calculateFruitStatus(
      totalElapsedSeconds: usedMs ~/ 1000,
      limitSeconds: limitSeconds,
    );

    switch (status['stateName']) {
    // 3단계: 썩은 과일
      case 'damaged':
        await OverlayService.hide();

        return DamagedStatusScreen(
          fruit: fruit,
        );

    // 2단계: 갉아 먹히는 과일
      case 'eating':
        return EatingStatusScreen(
          fruit: fruit,
          pollution: status['pollution'] as int,
          initialUsedMilliseconds: usedMs,
          limitSeconds: limitSeconds,
        );

    // 1단계: 건강한 과일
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
        // 데이터 불러오는 중
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Color(0xFFD9F1FF),
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // 데이터 조회 실패
        if (snapshot.hasError) {
          return Scaffold(
            backgroundColor:
            const Color(0xFFD9F1FF),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '데이터를 불러오지 못했습니다.',
                  ),

                  const SizedBox(height: 16),

                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _screenFuture =
                            _resolveInitialScreen();
                      });
                    },
                    child: const Text('다시 시도'),
                  ),
                ],
              ),
            ),
          );
        }

        return snapshot.data ??
            const SelectFruitScreen();
      },
    );
  }
}
