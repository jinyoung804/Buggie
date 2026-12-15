import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../screens/login_screen.dart';
import '../screens/onboarding_screen.dart';

// 공통 색상
const Color menuBlue = Color(0xFF29AEEF);
const Color logoutRed = Color(0xFFFF6868);

// 메뉴 종류
enum MenuAction {
  missions,
  guide,
  logout,
}

// 공통 햄버거 메뉴
class BuggieMenu extends StatelessWidget {
  final Color color;
  final bool inMissions;

  const BuggieMenu({
    super.key,
    this.color = menuBlue,
    this.inMissions = false,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<MenuAction>(
      tooltip: '메뉴',

      // 햄버거 버튼
      icon: Icon(
        Icons.menu_rounded,
        color: color,
        size: 32,
      ),

      // 메뉴 위치
      position: PopupMenuPosition.under,
      offset: const Offset(-8, 8),

      // 메뉴 디자인
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: const Color(0x4429AEEF),

      constraints: const BoxConstraints(
        minWidth: 155,
        maxWidth: 155,
      ),

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(
          color: Color(0xFFD9F1FF),
          width: 1.5,
        ),
      ),

      // 메뉴 선택 시 동작
      onSelected: (value) {
        switch (value) {

        // 미션 현황
          case MenuAction.missions:
            if (!inMissions) {
              Navigator.pushNamed(
                context,
                '/missions',
              );
            }
            break;

        // 가이드 다시 보기
          case MenuAction.guide:
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (pageContext) => Scaffold(
                  backgroundColor:
                  const Color(0xFFFAF7F1),

                  appBar: AppBar(
                    backgroundColor:
                    const Color(0xFFFAF7F1),
                    surfaceTintColor:
                    Colors.transparent,
                    elevation: 0,

                    leading: const BuggieBackButton(),
                  ),

                  body: OnboardingScreen(
                    onComplete: () {
                      Navigator.pop(pageContext);
                    },
                  ),
                ),
              ),
            );
            break;

        // 로그아웃
          case MenuAction.logout:
            confirmBuggieLogout(context);
            break;
        }
      },

      // 메뉴 목록
      itemBuilder: (context) => [

        // 미션 현황
        PopupMenuItem<MenuAction>(
          value: MenuAction.missions,
          enabled: !inMissions,
          height: 52,

          child: Center(
            child: Text(
              '미션 현황',
              style: TextStyle(
                color: inMissions
                    ? const Color(0xFFACDDF5)
                    : menuBlue,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),

        // 구분선
        const PopupMenuDivider(
          height: 1,
        ),

        // 가이드
        const PopupMenuItem<MenuAction>(
          value: MenuAction.guide,
          height: 52,

          child: Center(
            child: Text(
              '가이드',
              style: TextStyle(
                color: menuBlue,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),

        // 구분선
        const PopupMenuDivider(
          height: 1,
        ),

        // 로그아웃
        const PopupMenuItem<MenuAction>(
          value: MenuAction.logout,
          height: 52,

          child: Center(
            child: Text(
              '로그아웃',
              style: TextStyle(
                color: logoutRed,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// 로그아웃 확인 팝업
Future<void> confirmBuggieLogout(
    BuildContext context,
    ) async {
  final bool? result = await showDialog<bool>(
    context: context,

    builder: (dialogContext) {
      return Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,

        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),

        child: Padding(
          padding: const EdgeInsets.all(24),

          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [

              const SizedBox(height: 10),

              // 제목
              const Text(
                '로그아웃',
                style: TextStyle(
                  color: menuBlue,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),

              const SizedBox(height: 16),

              // 안내 문구
              const Text(
                '정말 로그아웃 하시겠어요?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF555555),
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),

              const SizedBox(height: 28),

              // 취소 및 확인 버튼
              Row(
                children: [

                  // 취소
                  Expanded(
                    child: SizedBox(
                      height: 48,

                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(
                            dialogContext,
                            false,
                          );
                        },

                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                          const Color(0xFFE5F5FF),
                          foregroundColor: menuBlue,
                          elevation: 0,

                          shape: RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(12),
                          ),
                        ),

                        child: const Text(
                          '취소',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 12),

                  // 로그아웃
                  Expanded(
                    child: SizedBox(
                      height: 48,

                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(
                            dialogContext,
                            true,
                          );
                        },

                        style: ElevatedButton.styleFrom(
                          backgroundColor: logoutRed,
                          foregroundColor: Colors.white,
                          elevation: 0,

                          padding: EdgeInsets.zero,

                          shape: RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(12),
                          ),
                        ),

                        child: const Text(
                          '로그아웃',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );

  // 취소 시 현재 화면 유지
  if (result != true || !context.mounted) return;

  final navigator = Navigator.of(
    context,
    rootNavigator: true,
  );

  try {
    // Firebase 로그아웃
    await FirebaseAuth.instance.signOut();

    if (!navigator.mounted) return;

    // 기존 화면 기록 제거 후 첫 화면 이동
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const LoginScreen(),
      ),
          (route) => false,
    );

  } catch (e) {
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('로그아웃에 실패했습니다.'),
      ),
    );
  }
}

// 공통 뒤로가기 버튼
class BuggieBackButton extends StatelessWidget {
  final VoidCallback? onRoot;

  const BuggieBackButton({
    super.key,
    this.onRoot,
  });

  @override
  Widget build(BuildContext context) {
    final canGoBack =
        ModalRoute.of(context)?.canPop ?? false;

    // 돌아갈 화면이 없으면 버튼 숨기기
    if (!canGoBack && onRoot == null) {
      return const SizedBox.shrink();
    }

    return IconButton(
      tooltip: '뒤로가기',

      onPressed: () {
        if (Navigator.canPop(context)) {
          Navigator.maybePop(context);
        } else {
          onRoot?.call();
        }
      },

      icon: Container(
        width: 32,
        height: 32,

        decoration: const BoxDecoration(
          color: Color(0xFF4FC3F7),
          shape: BoxShape.circle,
        ),

        child: const Icon(
          Icons.arrow_back_rounded,
          color: Colors.white,
          size: 21,
        ),
      ),
    );
  }
}

// 과일 선택 화면의 안드로이드 뒤로가기 처리
class FruitSelectionRoot extends StatelessWidget {
  final Widget child;

  const FruitSelectionRoot({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final isRoot =
        ModalRoute.of(context)?.isFirst == true;

    return PopScope<Object?>(
      canPop: !isRoot,

      onPopInvokedWithResult: (didPop, result) {
        if (!didPop &&
            isRoot &&
            context.mounted &&
            ModalRoute.of(context)?.isCurrent == true) {
          confirmBuggieLogout(context);
        }
      },

      child: child,
    );
  }
}