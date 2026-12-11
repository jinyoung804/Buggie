import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart'; // 추가됨

import 'fruit_repository.dart'; // 데이터 저장 파일 불러오기
import 'screens/login_screen.dart';
import 'screens/time_screen.dart';
import 'screens/select_fruit_screen.dart';
import 'screens/quest_inventory_screen.dart';

import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

void main() async {
  // 1. 비동기 작업(Firebase 초기화) 전 플러터 바인딩 초기화
  WidgetsFlutterBinding.ensureInitialized();

  // 2. Firebase 연결 완료할 때까지 대기
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 3. 기존대로 앱 실행
  runApp(const BuggieApp());
}

class BuggieApp extends StatelessWidget {
  const BuggieApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          // 1. 자동 로그인 여부(토큰) 확인 중일 때 로딩 화면 표시
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          // 2. 로그인된 상태라면 과일 선택 화면으로 자동 이동
          // (타이머 화면으로 바로 가길 원하시면 SelectFruitScreen()을 TimeScreen()으로 바꾸세요)
          if (snapshot.hasData) {
            return const SelectFruitScreen();
          }
          // 3. 비로그인 상태라면 시작(로그인) 화면으로 이동
          return const LoginScreen();
        },
      ),
    );
  }
}

// 기능 테스트용 화면 (필요 시 임시 연결)
class TempTestScreen extends StatefulWidget {
  const TempTestScreen({super.key});

  @override
  State<TempTestScreen> createState() => _TempTestScreenState();
}

class _TempTestScreenState extends State<TempTestScreen> {
  int condition = 100; // freshness -> condition 으로 변경
  int bugs = 0;
  int totalTime = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  // 저장된 데이터 불러오기
  void _loadData() async {
    final data = await FruitRepository.getFruitData('apple');
    setState(() {
      condition = data['condition']!;
      bugs = data['bugs']!;
      totalTime = data['totalTime']!;
    });
  }

  // 10분 사용 테스트
  void _usePhone() async {
    final updated = await FruitRepository.updateUsage(
      fruitId: 'apple',
      addedMinutes: 10,
    );
    setState(() {
      condition = updated['condition']!;
      bugs = updated['bugs']!;
      totalTime = updated['totalTime']!;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('기능 테스트용 화면')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('사과 상태(Condition): $condition%'),
            Text('벌레: $bugs마리'),
            Text('사용 시간: $totalTime분'),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _usePhone,
              child: const Text('10분 사용 테스트'),
            ),
          ],
        ),
      ),
    );
  }
}