import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../services/overlay_service.dart';
import '../widgets/auth_background.dart';
import 'login_form_screen.dart';
import 'join_form_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isGoogleLoading = false;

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

  // 구글 로그인 및 신규 사용자 Firestore 초기 데이터 생성
  Future<void> _handleGoogleLogin() async {
    if (_isGoogleLoading) return;

    setState(() => _isGoogleLoading = true);

    try {
      // 1. Google 계정 선택 창 실행 (google_sign_in 7.x API)
      final GoogleSignInAccount googleUser =
      await GoogleSignIn.instance.authenticate();

      // 2. Google 인증 토큰(idToken) 발급
      final GoogleSignInAuthentication googleAuth =
          googleUser.authentication;

      if (googleAuth.idToken == null) {
        throw Exception('Google 인증 토큰을 가져오지 못했습니다.');
      }

      // 3. Firebase 인증 자격 증명 생성 및 로그인
      final OAuthCredential credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      final UserCredential userCredential = await FirebaseAuth.instance
          .signInWithCredential(credential)
          .timeout(const Duration(seconds: 10));

      final User? user = userCredential.user;
      if (user == null) {
        throw Exception('Firebase 사용자 정보를 확인할 수 없습니다.');
      }

// 4. 신규 사용자 여부 확인 후 초기 데이터 생성 (기존 사용자는 데이터 유지)
      final userRef = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid);

      final userDoc = await userRef.get().timeout(
        const Duration(seconds: 10),
      );

      if (!userDoc.exists) {
        final batch = FirebaseFirestore.instance.batch();

        batch.set(userRef, {
          'email': user.email ?? googleUser.email,
          'selectedFruit': 'apple',
          'pollutionRate': 0,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        batch.set(
          userRef.collection('fruitData').doc('current'),
          {
            'fruitId': 'blueberry',
            'limitMinutes': 30,
            'startTime': null,
            'pausedAt': null,
            'totalPausedSeconds': 0,
            'isTimerRunning': false,
            'fruitState': 'healthy',
            'damageProgress': 0.0,
            'updatedAt': FieldValue.serverTimestamp(),
          },
        );

        await batch.commit().timeout(const Duration(seconds: 10));
      }

    // 5. 로그인 성공 후 세션 복구/초기 화면 분기로 이동
    if (mounted) {
    Navigator.pushNamedAndRemoveUntil(
    context,
    '/session',
    (route) => false,
    );
    }
    } on GoogleSignInException catch (e) {
    // 사용자가 계정 선택 창을 직접 닫은 경우는 에러 메시지 띄우지 않음
    if (e.code != GoogleSignInExceptionCode.canceled) {
    _showMessage('구글 로그인에 실패했습니다. (${e.code.name})');
    }
    } on TimeoutException {
    _showMessage('서버 응답 시간이 초과되었습니다. 인터넷 연결을 확인해주세요.');
    } on FirebaseAuthException catch (e) {
    String message = 'Firebase 인증에 실패했습니다.';
    if (e.code == 'account-exists-with-different-credential') {
    message = '이미 다른 로그인 방식으로 가입된 이메일입니다.';
    } else if (e.code == 'network-request-failed') {
    message = '인터넷 연결을 확인해주세요.';
    } else if (e.code == 'user-disabled') {
    message = '비활성화된 계정입니다.';
    }
    _showMessage(message);
    } on FirebaseException {
    _showMessage('로그인은 완료됐지만 사용자 데이터 확인 중 오류가 발생했습니다.');
    } catch (e) {
    debugPrint('[LoginScreen] 구글 로그인 오류: $e');
    _showMessage('구글 로그인 처리 중 오류가 발생했습니다.');
    } finally {
    if (mounted) {
    setState(() => _isGoogleLoading = false);
    }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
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
            onPressed: _isGoogleLoading
                ? null
                : () {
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
            onPressed: _isGoogleLoading
                ? null
                : () {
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
                onTap: _isGoogleLoading ? null : _handleGoogleLogin,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                  ),
                  child: Row(
                    children: [
                      if (_isGoogleLoading)
                        const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Color(0xFF29AEEF),
                          ),
                        )
                      else
                        Image.asset(
                          'assets/images/google_logo.png',
                          width: 24,
                          height: 24,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),

                      const SizedBox(width: 12),

                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _isGoogleLoading
                                ? 'Signing in with Google...'
                                : 'Continue with Google',
                            style: const TextStyle(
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