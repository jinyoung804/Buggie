import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/overlay_service.dart';
import '../widgets/auth_background.dart';
import 'login_form_screen.dart';
import 'join_form_screen.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  // 개발용 애벌레 테스트 메뉴
  void _showOverlayTest(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.bug_report),
                title: const Text('애벌레 띄우기'),
                onTap: () async {
                  Navigator.pop(sheetContext);

                  final permitted =
                  await OverlayService.requestPermission();

                  if (permitted) {
                    await OverlayService.show();
                  }
                },
              ),

              ListTile(
                leading: const Icon(Icons.visibility_off),
                title: const Text('애벌레 숨기기'),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await OverlayService.hide();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // 예린이 구글 로그인 기능 연결 예정
  void _handleGoogleLogin(BuildContext context) {
    // TODO: Firebase Google 로그인 연동

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('구글 로그인 기능 준비 중입니다.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;

    return AuthBackground(
      showLogo: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // BUGGIE 로고
          GestureDetector(
            onLongPress: kDebugMode
                ? () => _showOverlayTest(context)
                : null,
            child: Image.asset(
              'assets/images/login_logo.png',
              width: w * 0.42,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),

          const SizedBox(height: 60),

          // 회원가입 버튼
          AuthButton(
            text: 'Sign Up',
            alignLeft: true,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const JoinFormScreen(),
                ),
              );
            },
          ),

          const SizedBox(height: 14),

          // 로그인 버튼
          AuthButton(
            text: 'Log In',
            isWhite: true,
            alignLeft: true,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const LoginFormScreen(),
                ),
              );
            },
          ),

          const SizedBox(height: 14),

          // 구글 로그인 버튼
          Container(
            width: double.infinity,
            height: 60,
            padding: const EdgeInsets.only(bottom: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFB5DDF3),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),

                // 구글 로그인 기능 연결 위치
                onTap: () => _handleGoogleLogin(context),

                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                  ),
                  child: Row(
                    children: [
                      Image.asset(
                        'assets/images/google_logo.png',
                        width: 24,
                        height: 24,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),

                      const SizedBox(width: 12),

                      const Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Continue with Google',
                            style: TextStyle(
                              color: Color(0xFF444444),
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}