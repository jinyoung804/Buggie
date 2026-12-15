import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../widgets/auth_background.dart';

class LoginFormScreen extends StatefulWidget {
  const LoginFormScreen({super.key});

  @override
  State<LoginFormScreen> createState() =>
      _LoginFormScreenState();
}

class _LoginFormScreenState extends State<LoginFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;

  // Firebase 로그인
  Future<void> _submitLogin() async {
    if (_isLoading) return;

    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    setState(() => _isLoading = true);

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      // 로그인 성공 후 저장된 상태 복구
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/session',
              (route) => false,
        );
      }
    } on FirebaseAuthException catch (e) {
      String message = '로그인에 실패했습니다.';

      if (e.code == 'invalid-credential' ||
          e.code == 'user-not-found' ||
          e.code == 'wrong-password') {
        message = '이메일 또는 비밀번호가 올바르지 않습니다.';
      } else if (e.code == 'too-many-requests') {
        message = '로그인 시도가 너무 많습니다. 잠시 후 다시 시도해주세요.';
      } else if (e.code == 'network-request-failed') {
        message = '인터넷 연결을 확인해주세요.';
      } else if (e.code == 'invalid-email') {
        message = '올바른 이메일 형식이 아닙니다.';
      }

      _showMessage(message);
    } catch (e) {
      _showMessage('로그인 처리 중 오류가 발생했습니다.');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // 오류 메시지 표시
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
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthBackground(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 로그인 제목
            const Text(
              'Log In',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF29AEEF),
                fontSize: 30,
                fontWeight: FontWeight.w900,
              ),
            ),

            const SizedBox(height: 18),

            // 이메일 입력
            AuthInput(
              controller: _emailController,
              hintText: 'e-mail',
              keyboardType: TextInputType.emailAddress,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return '이메일을 입력해주세요.';
                }

                if (!RegExp(
                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                ).hasMatch(value.trim())) {
                  return '올바른 이메일 형식이 아닙니다.';
                }

                return null;
              },
            ),

            const SizedBox(height: 14),

            // 비밀번호 입력
            AuthInput(
              controller: _passwordController,
              hintText: 'password',
              obscureText: true,
              textInputAction: TextInputAction.done,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return '비밀번호를 입력해주세요.';
                }

                if (value.trim().length < 6) {
                  return '비밀번호는 6자 이상이어야 합니다.';
                }

                return null;
              },
            ),

            const SizedBox(height: 40),

            // 로그인 버튼
            AuthButton(
              text: _isLoading ? '로그인 중...' : 'Log In',
              onPressed: _isLoading ? null : _submitLogin,
            ),
          ],
        ),
      ),
    );
  }
}