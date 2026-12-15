import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../widgets/auth_background.dart';

class JoinFormScreen extends StatefulWidget {
  const JoinFormScreen({super.key});

  @override
  State<JoinFormScreen> createState() =>
      _JoinFormScreenState();
}

class _JoinFormScreenState extends State<JoinFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController =
  TextEditingController();

  bool _isLoading = false;

  // Firebase 회원가입
  Future<void> _submitJoin() async {
    if (_isLoading) return;

    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    setState(() => _isLoading = true);

    try {
      // 1. Firebase 계정 생성
      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
        email: email,
        password: password,
      )
          .timeout(const Duration(seconds: 10));

      final uid = credential.user!.uid;

      // 2. 회원별 초기 데이터 저장
      final userRef = FirebaseFirestore.instance
          .collection('users')
          .doc(uid);

      final batch = FirebaseFirestore.instance.batch();

      batch.set(userRef, {
        'email': email,
        'selectedFruit': 'apple',
        'pollutionRate': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // 3. 회원별 초기 과일 데이터 저장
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

      // 두 문서를 함께 저장
      await batch.commit().timeout(
        const Duration(seconds: 10),
      );

      // 4. 회원가입 성공 후 과일 선택 화면으로 이동
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/session',
              (route) => false,
        );
      }
    } on TimeoutException {
      _showMessage(
        '서버 응답 시간이 초과되었습니다. 인터넷 연결을 확인해주세요.',
      );
    } on FirebaseAuthException catch (e) {
      String message = '회원가입에 실패했습니다.';

      if (e.code == 'weak-password') {
        message = '비밀번호는 6자 이상이어야 합니다.';
      } else if (e.code == 'email-already-in-use') {
        message = '이미 사용 중인 이메일입니다.';
      } else if (e.code == 'invalid-email') {
        message = '유효하지 않은 이메일 형식입니다.';
      } else if (e.code == 'network-request-failed') {
        message = '인터넷 연결을 확인해주세요.';
      }

      _showMessage(message);
    } on FirebaseException {
      _showMessage(
        '계정은 생성됐지만 초기 데이터 저장에 실패했습니다.',
      );
    } catch (e) {
      _showMessage('회원가입 처리 중 오류가 발생했습니다.');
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
    _confirmPasswordController.dispose();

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
            // 회원가입 제목
            const Text(
              'Sign Up',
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

            const SizedBox(height: 14),

            // 비밀번호 확인
            AuthInput(
              controller: _confirmPasswordController,
              hintText: 'confirm password',
              obscureText: true,
              textInputAction: TextInputAction.done,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return '비밀번호를 다시 입력해주세요.';
                }

                if (value != _passwordController.text) {
                  return '비밀번호가 일치하지 않습니다.';
                }

                return null;
              },
            ),

            const SizedBox(height: 30),

            // 회원가입 버튼
            AuthButton(
              text: _isLoading ? '가입 처리 중...' : 'Sign Up',
              onPressed: _isLoading ? null : _submitJoin,
            ),
          ],
        ),
      ),
    );
  }
}