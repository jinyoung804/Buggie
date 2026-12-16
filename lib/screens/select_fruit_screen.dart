import 'package:flutter/material.dart';

import '../widgets/buggie_menu.dart';
import '../data/fruit_catalog.dart';
import '../services/fruit_service.dart';
import 'time_screen.dart';

class SelectFruitScreen extends StatefulWidget {
  const SelectFruitScreen({super.key});

  @override
  State<SelectFruitScreen> createState() => _SelectFruitScreenState();
}

class _SelectFruitScreenState extends State<SelectFruitScreen> {
  // 기본값: 첫 번째 과일 선택
  int selectedIndex = 0;

  // NEXT 버튼 중복 클릭 방지
  bool _isSaving = false;

  // 과일 선택 저장 및 타이머 화면 이동
  Future<void> _goToTimer() async {
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final selectedFruit = fruitCatalog[selectedIndex];
      final firebaseService = FirebaseService();

      final bool isSaved = await firebaseService.saveSelectedFruit(
        fruitId: selectedFruit.id,
        limitMinutes: selectedFruit.limitMinutes,
      );

      if (!mounted) return;

      if (!isSaved) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('과일 선택 저장에 실패했습니다. 네트워크를 확인해 주세요.')),
        );
        return;
      }

      if (ModalRoute.of(context)?.isCurrent != true) return;

      // 타이머 화면으로 이동
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TimerScreen(fruit: selectedFruit),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('과일 저장 중 오류가 발생했습니다.')));
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // 안드로이드 자체 뒤로가기 처리
    return FruitSelectionRoot(
      child: Scaffold(
        backgroundColor: const Color(0xFFD9F1FF),

        // 상단 헤더
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,

          // 뒤로가기 버튼
          leading: BuggieBackButton(
            onRoot: () {
              confirmBuggieLogout(context);
            },
          ),

          // 화면 제목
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

          // 햄버거 메뉴
          actions: const [
            BuggieMenu(color: Color(0xFF2EACFF)),
            SizedBox(width: 8),
          ],
        ),

        body: SafeArea(
          top: false,

          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),

            child: Column(
              children: [
                // 과일 선택 목록
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),

                  itemCount: fruitCatalog.length,

                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 23,
                    childAspectRatio: 0.9,
                  ),

                  itemBuilder: (context, index) {
                    final bool isSelected = selectedIndex == index;

                    final fruit = fruitCatalog[index];

                    return GestureDetector(
                      onTap: _isSaving
                          ? null
                          : () {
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
                                child: Transform.scale(
                                  scale: fruit.id == 'apple' ? 0.80 : 1.0,
                                  child: Image.asset(
                                    fruit.imagePath,
                                    fit: BoxFit.contain,
                                    filterQuality: FilterQuality.high,
                                  ),
                                ),
                              ),
                            ),
                          ),
// 과일별 제한 시간 정보 버튼
                          Positioned(
                            top: 2,
                            right: 2,
                            child: IconButton(
                              tooltip: '제한 시간 안내',
                              icon: const Icon(
                                Icons.info,
                                color: Color(0xFFB5B5B5),
                                size: 22,
                              ),
                              onPressed: () {
                                showDialog<void>(
                                  context: context,
                                  builder: (dialogContext) {
                                    return AlertDialog(
                                      backgroundColor: Colors.white,
                                      surfaceTintColor: Colors.transparent,

                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(24),
                                      ),

                                      contentPadding: const EdgeInsets.fromLTRB(
                                        24, 28, 24, 20,
                                      ),

                                      content: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          // 과일 이미지
                                          Image.asset(
                                            fruit.imagePath,
                                            width: 100,
                                            height: 100,
                                            fit: BoxFit.contain,
                                          ),

                                          const SizedBox(height: 16),

                                          // 과일 이름
                                          Text(
                                            fruit.name,
                                            style: const TextStyle(
                                              fontSize: 23,
                                              fontWeight: FontWeight.w900,
                                              color: Color(0xFF29AEEF),
                                            ),
                                          ),

                                          const SizedBox(height: 12),

                                          // 제한 시간
                                          Container(
                                            width: double.infinity,
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 12,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFD9F1FF),
                                              borderRadius: BorderRadius.circular(14),
                                            ),
                                            child: Text(
                                              '제한 시간 ${fruit.limitMinutes}분',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF29AEEF),
                                              ),
                                            ),
                                          ),

                                          const SizedBox(height: 16),

                                          const Text(
                                            '제한 시간을 초과하면\n'
                                                '애벌레가 나타나기 시작해요.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 15,
                                              height: 1.5,
                                              color: Color(0xFF555555),
                                            ),
                                          ),

                                          const SizedBox(height: 22),

                                          // 확인 버튼
                                          SizedBox(
                                            width: double.infinity,
                                            height: 48,
                                            child: ElevatedButton(
                                              onPressed: () {
                                                Navigator.pop(dialogContext);
                                              },
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                const Color(0xFF2EACFF),
                                                foregroundColor: Colors.white,
                                                elevation: 0,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                  BorderRadius.circular(14),
                                                ),
                                              ),
                                              child: const Text(
                                                '확인',
                                                style: TextStyle(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                          // 선택된 과일 카드 테두리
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
                      onPressed: _isSaving ? null : _goToTimer,

                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        disabledBackgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        elevation: 0,

                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),

                      child: _isSaving
                          // Firebase 저장 중 로딩 표시
                          ? const SizedBox(
                              width: 26,
                              height: 26,

                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 3,
                              ),
                            )
                          : const Text(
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
        ),
      ),
    );
  }
}
