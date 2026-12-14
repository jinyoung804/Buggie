import 'package:flutter/material.dart';

import 'data/fruit_catalog.dart';
import 'screens/fruit_status_screen.dart';
import 'screens/eating_status_screen.dart';
import 'screens/damaged_status_screen.dart';
import 'screens/quest_inventory_screen.dart';
import 'screens/login_screen.dart';
import 'screens/select_fruit_screen.dart';

// 개발용 화면 설정
// 0 : 일반 실행 (과일 선택부터 시작)
// 1 : 건강한 과일 화면
// 2 : 갉아 먹히는 과일 화면
// 3 : 썩은 과일 화면
// 4 : 미션 기록 화면
const int previewStage = 2;

// 개발용 미리보기 과일
const String previewFruitId = 'blueberry';

// 2단계 테스트용 오염도
const int testPollution = 95;

// 로그인 건너뛰기
const bool skipLoginForDevelopment = true;

void main() {
  runApp(const BuggieApp());
}

class BuggieApp extends StatelessWidget {
  const BuggieApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: _getHomeScreen(),
    );
  }

  Widget _getHomeScreen() {
    switch (previewStage) {
      case 1:
        return FruitStatusScreen(
          fruit: fruitCatalog.firstWhere(
                (fruit) => fruit.id == previewFruitId,
          ),
        );

      case 2:
        return EatingStatusScreen(
          fruit: fruitCatalog.firstWhere(
                (fruit) => fruit.id == previewFruitId,
          ),
          pollution: testPollution,
        );

      case 3:
        return DamagedStatusScreen(
          fruit: fruitCatalog.firstWhere(
                (fruit) => fruit.id == previewFruitId,
          ),
        );

      case 4:
        return QuestInventoryScreen.preview();

      default:
        return skipLoginForDevelopment
            ? const SelectFruitScreen()
            : const LoginScreen();
    }
  }
}