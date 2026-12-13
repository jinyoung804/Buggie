import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class JoinFormScreen extends StatefulWidget {
  const JoinFormScreen({super.key});

  @override
  State<JoinFormScreen> createState() => _JoinFormScreenState();
}

class _JoinFormScreenState extends State<JoinFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;

  Future<void> _submitJoin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      // 1. Firebase Auth 계정 생성 (최대 10초 대기)
      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      )
          .timeout(const Duration(seconds: 10));

      // 2. 회원별 초기 데이터 Firestore 분리 저장 (최대 10초 대기)
      final uid = credential.user!.uid;
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'email': _emailController.text.trim(),
        'selectedFruit': 'apple', // 기존 호환용 유지
        'pollutionRate': 0,       // 기존 호환용 유지
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(), // 추가됨
      }).timeout(const Duration(seconds: 10));

      // 3. 회원별 현재 과일 데이터(users/{uid}/fruitData/current) 초기 구조 생성
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('fruitData')
          .doc('current')
          .set({
        'fruitId': 'blueberry',
        'limitMinutes': 30,
        'startTime': null,
        'pausedAt': null,
        'totalPausedSeconds': 0,
        'isTimerRunning': false,
        'fruitState': 'healthy',
        'damageProgress': 0.0,
        'updatedAt': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 10));

      if (mounted) Navigator.popUntil(context, (route) => route.isFirst);
    } on TimeoutException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('서버 응답 시간이 초과되었습니다. 인터넷 연결을 확인해주세요.')),
        );
      }
    } on FirebaseAuthException catch (e) {
      String message = 'Auth 에러 [${e.code}]: ${e.message}';
      if (e.code == 'weak-password') {
        message = '비밀번호는 6자 이상이어야 합니다.';
      } else if (e.code == 'email-already-in-use') {
        message = '이미 사용 중인 이메일입니다.';
      } else if (e.code == 'invalid-email') {
        message = '유효하지 않은 이메일 형식입니다.';
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('기타 에러: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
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
    return Scaffold(
      backgroundColor: const Color(0xFF5BB7F2),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'JOIN',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 32),
                _buildInputBox(
                  controller: _emailController,
                  hintText: 'email',
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return '이메일을 입력해주세요.';
                    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value.trim())) {
                      return '올바른 이메일 형식이 아닙니다.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                _buildInputBox(
                  controller: _passwordController,
                  hintText: 'password (6자 이상)',
                  obscureText: true,
                  validator: (value) {
                    if (value == null || value.isEmpty) return '비밀번호를 입력해주세요.';
                    if (value.length < 6) return '비밀번호는 6자 이상이어야 합니다.';
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                _buildInputBox(
                  controller: _confirmPasswordController,
                  hintText: 'password check',
                  obscureText: true,
                  validator: (value) {
                    if (value == null || value.isEmpty) return '비밀번호 확인을 입력해주세요.';
                    if (value != _passwordController.text) return '비밀번호가 일치하지 않습니다.';
                    return null;
                  },
                ),
                const SizedBox(height: 32),
                Container(
                  height: 68,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1689C9),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: const Color(0xFF1CA7F5),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      onTap: _isLoading ? () {} : _submitJoin,
                      borderRadius: BorderRadius.circular(14),
                      child: Center(
                        child: Text(
                          _isLoading ? '가입 처리 중...' : 'join',
                          style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInputBox({
    required TextEditingController controller,
    required String hintText,
    bool obscureText = false,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      validator: validator,
      decoration: InputDecoration(
        hintText: hintText,
        filled: true,
        fillColor: Colors.white,
        errorStyle: const TextStyle(color: Color(0xFFFFF3B0), fontWeight: FontWeight.bold),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      ),
    );
  }
}