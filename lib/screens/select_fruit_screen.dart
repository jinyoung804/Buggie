import 'package:flutter/material.dart';
import '../data/fruit_catalog.dart';
import '../services/fruit_service.dart';
import 'time_screen.dart';
import 'quest_inventory_screen.dart';

class SelectFruitScreen extends StatefulWidget {
  const SelectFruitScreen({super.key});

  @override
  State<SelectFruitScreen> createState() => _SelectFruitScreenState();
}

class _SelectFruitScreenState extends State<SelectFruitScreen> {
  // 기본값: 블루베리 선택
  int selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFD9F1FF),

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,

        // 뒤로가기 버튼
        leading: IconButton(
          icon: Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: Color(0xFF4FC3F7),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.arrow_back,
              color: Colors.white,
              size: 20,
            ),
          ),
          onPressed: () {
            Navigator.maybePop(context);
          },
        ),

        title: const Text(
          'FRUIT SHOP',
          style: TextStyle(
            color: Color(0xFF29B6F6),
            fontSize: 20,
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
          ),
        ),

        centerTitle: true,

        actions: [
          IconButton(
            icon: const Icon(
              Icons.menu,
              color: Color(0xFF2EACFF),
              size: 30,
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const QuestInventoryScreen()),
              );
            },
          ),
        ],
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // 과일 선택 목록
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: fruitCatalog.length,
              gridDelegate:
              const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 23,
                childAspectRatio: 0.9,
              ),
              itemBuilder: (context, index) {
                final bool isSelected = selectedIndex == index;
                final fruit = fruitCatalog[index];

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      selectedIndex = index;
                    });
                  },
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // 과일 카드
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xFFD7D7D7),
                                offset: Offset(0, 10),
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.all(12),
                          child: Center(
                            child: Image.asset(
                              fruit.imagePath,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),

                      // 선택된 카드 테두리
                      if (isSelected)
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          bottom: -10,
                          child: IgnorePointer(
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(19),
                                border: Border.all(
                                  color: const Color(0xFF29B6F6),
                                  width: 5.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 24),

            // NEXT 버튼
            SizedBox(
              width: double.infinity,
              height: 60,
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF2EACFF),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0xFF0288D1),
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: () async {
                    // 선택한 과일 정보 가져오기
                    final selectedFruit = fruitCatalog[selectedIndex];
                    final firebaseService = FirebaseService();

                    final bool isSaved = await firebaseService.saveSelectedFruit(
                      fruitId: selectedFruit.id,
                      limitMinutes: selectedFruit.limitMinutes,
                    );

                    if (!context.mounted) return;

                    if (!isSaved) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('과일 선택 저장에 실패했습니다. 네트워크를 확인해 주세요.'),
                        ),
                      );
                      return;
                    }

                    // 타이머 화면으로 이동
                    // 실제 사용 시간 측정은 START 버튼을 눌렀을 때 시작
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => TimerScreen(
                          fruit: selectedFruit,
                        ),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'NEXT',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
