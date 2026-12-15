import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart'; // 추가


class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // 1. 회원가입 (이메일, 비밀번호, 비밀번호 확인)
  Future<UserCredential?> signUpWithEmail({
    required String email,
    required String password,
    required String passwordConfirm,
  }) async {
    // 1-1. 비밀번호 일치 여부 1차 검증 (앱 내 로직)
    if (password != passwordConfirm) {
      throw Exception('비밀번호가 일치하지 않습니다.');
    }

    // 1-2. Firebase 회원가입 요청
    try {
      UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      return userCredential;
    } on FirebaseAuthException catch (e) {
      // Firebase에서 던져주는 에러 처리 (예: 이미 가입된 이메일, 비밀번호 6자리 미만 등)
      print('회원가입 실패: ${e.code} - ${e.message}');
      rethrow;
    }
  }

  // 2. 로그인 (이메일, 비밀번호)
  Future<UserCredential?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return userCredential;
    } on FirebaseAuthException catch (e) {
      // Firebase에서 던져주는 에러 처리 (예: 잘못된 비밀번호, 존재하지 않는 이메일 등)
      print('로그인 실패: ${e.code} - ${e.message}');
      rethrow;
    }
  }

  // 4. 현재 로그인된 사용자 정보 확인
  User? get currentUser => _auth.currentUser;

  // 5. 현재 로그인된 사용자 UID 반환
  String? getCurrentUserUid() => _auth.currentUser?.uid;

// 6. 로그아웃
  Future<bool> logout() async {
    try {
      await GoogleSignIn.instance.signOut(); // 추가 (구글 계정 선택 초기화)
      await _auth.signOut();
      return true;
    } catch (e) {
      print('로그아웃 실패: $e');
      return false;
    }
  }
}