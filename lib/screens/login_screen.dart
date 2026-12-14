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

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;

    return AuthBackground(
      showLogo: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 파란색 BUGGIE 로고
          GestureDetector(
            onLongPress: kDebugMode
                ? () => _showOverlayTest(context)
                : null,
            child: Image.asset(
              'assets/images/login_logo.png',
              width: w * 0.46,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),

          const SizedBox(height: 24),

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
        ],
      ),
    );
  }
}