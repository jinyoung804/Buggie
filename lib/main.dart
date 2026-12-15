import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'data/fruit_catalog.dart';

import 'screens/fruit_status_screen.dart';
import 'screens/eating_status_screen.dart';
import 'screens/damaged_status_screen.dart';
import 'screens/quest_inventory_screen.dart';
import 'screens/login_screen.dart';
import 'screens/select_fruit_screen.dart';

// 개발용 화면 설정
// 0 : 일반 실행 (Firebase 로그인 확인)
// 1 : 건강한 과일 화면
// 2 : 갉아 먹히는 과일 화면
// 3 : 썩은 과일 화면
// 4 : 미션 기록 화면
const int previewStage = 0;

// 개발용 미리보기 과일
const String previewFruitId = 'apple';

// 2단계 테스트용 오염도
const int testPollution = 95;

// 개발 중 로그인 건너뛰기
// true : 과일 선택 화면부터 시작
// false : Firebase 로그인 확인
const bool skipLoginForDevelopment = false;

Future<void> main() async {
  // Flutter 초기화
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
      home: SelectFruitScreen(),
    );
  }

  Widget _getHomeScreen() {
    // 개발 환경에서만 미리보기 허용
    if (kDebugMode) {
      switch (previewStage) {
      // 1단계 : 건강한 과일
        case 1:
          return FruitStatusScreen(
            fruit: fruitCatalog.firstWhere(
                  (fruit) => fruit.id == previewFruitId,
            ),
          );

      // 2단계 : 갉아 먹히는 과일
        case 2:
          return EatingStatusScreen(
            fruit: fruitCatalog.firstWhere(
                  (fruit) => fruit.id == previewFruitId,
            ),
            pollution: testPollution,
          );

      // 3단계 : 썩은 과일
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

    // 일반 실행 : Firebase 로그인 상태 확인
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // 로그인 상태 확인 중
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // 로그인된 사용자
        if (snapshot.hasData) {
          return const SelectFruitScreen();
        }

        // 로그인하지 않은 사용자
        return const LoginScreen();
      },
    );
  }
}