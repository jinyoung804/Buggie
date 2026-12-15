import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class FirebaseService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// 현재 로그인한 사용자 UID 반환
  String? getCurrentUserUid() {
    return _auth.currentUser?.uid;
  }

  /// 현재 사용자의 과일/타이머 문서 참조 (users/{uid}/fruitData/current)
  DocumentReference? _currentFruitDoc() {
    final uid = getCurrentUserUid();
    if (uid == null) return null;
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('fruitData')
        .doc('current');
  }

  /// 1. 선택한 과일 저장
  Future saveSelectedFruit({
    required String fruitId,
    int limitMinutes = 60,
  }) async {
    try {
      final docRef = _currentFruitDoc();
      if (docRef == null) return false;

      await docRef.set({
        'fruitId': fruitId,
        'limitMinutes': limitMinutes,
        'startTime': null,
        'pausedAt': null,
        'totalPausedSeconds': 0,
        'isTimerRunning': false,
        'fruitState': 'healthy',
        'damageProgress': 0.0,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (e) {
      debugPrint('[FirebaseService] saveSelectedFruit 오류: $e');
      return false;
    }
  }

  /// 2. 현재 과일 및 타이머 전체 상태 조회
  Future getCurrentFruit() async {
    try {
      final docRef = _currentFruitDoc();
      if (docRef == null) return null;

      final snapshot = await docRef.get();
      if (!snapshot.exists) return null;
      return snapshot.data();
    } catch (e) {
      debugPrint('[FirebaseService] getCurrentFruit 오류: $e');
      return null;
    }
  }

  Future getTimerData() async {
    try {
      final docRef = _currentFruitDoc();
      if (docRef == null) return null;

      final snapshot = await docRef.get();
      if (!snapshot.exists) return null;

      final data = snapshot.data() as Map?;
      if (data == null) return null;

      return {
        'limitMinutes': data['limitMinutes'] ?? 60,
        'startTime': data['startTime'],
        'pausedAt': data['pausedAt'],
        'totalPausedSeconds': data['totalPausedSeconds'] ?? 0,
        'isTimerRunning': data['isTimerRunning'] ?? false,
      };
    } catch (e) {
      debugPrint('[FirebaseService] getTimerData 오류: $e');
      return null;
    }
  }

  /// 3. 타이머 시작 시간 및 미션 이름 저장
  Future saveTimerStart({
    String? fruitId,
    int? limitMinutes,
    String? missionName, // 추가
  }) async {
    try {
      final docRef = _currentFruitDoc();
      if (docRef == null) return false;

      final data = <String, dynamic>{
        'startTime': FieldValue.serverTimestamp(),
        'pausedAt': null,
        'totalPausedSeconds': 0,
        'isTimerRunning': true,
        'fruitState': 'healthy',
        'damageProgress': 0.0,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (fruitId != null) data['fruitId'] = fruitId;
      if (limitMinutes != null) data['limitMinutes'] = limitMinutes;
      if (missionName != null) data['missionName'] = missionName; // 추가

      await docRef.set(data, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('[FirebaseService] saveTimerStart 오류: $e');
      return false;
    }
  }
  /// 4. 타이머 일시정지
  Future pauseTimer() async {
    try {
      final docRef = _currentFruitDoc();
      if (docRef == null) return false;

      final snapshot = await docRef.get();
      final currentData = snapshot.data() as Map?;
      if (currentData == null || currentData['isTimerRunning'] != true) {
        return false;
      }

      await docRef.set({
        'pausedAt': FieldValue.serverTimestamp(),
        'isTimerRunning': false,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('[FirebaseService] pauseTimer 오류: $e');
      return false;
    }
  }

  /// 5. 타이머 재개
  Future resumeTimer() async {
    try {
      final docRef = _currentFruitDoc();
      if (docRef == null) return false;

      final snapshot = await docRef.get();
      final currentData = snapshot.data() as Map?;
      if (currentData == null) return false;

      int additionalPausedSeconds = 0;
      final pausedAt = currentData['pausedAt'];
      if (pausedAt is Timestamp) {
        final diff = DateTime.now().difference(pausedAt.toDate()).inSeconds;
        additionalPausedSeconds = diff > 0 ? diff : 0;
      }

      final prevTotal = (currentData['totalPausedSeconds'] as num?)?.toInt() ?? 0;

      await docRef.set({
        'pausedAt': null,
        'totalPausedSeconds': prevTotal + additionalPausedSeconds,
        'isTimerRunning': true,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('[FirebaseService] resumeTimer 오류: $e');
      return false;
    }
  }

  /// 6. 현재 과일 상태 및 손상 진행률 저장
  Future updateFruitState({
    required String fruitState,
    required double damageProgress,
  }) async {
    try {
      final docRef = _currentFruitDoc();
      if (docRef == null) return false;

      final clampedProgress = damageProgress.clamp(0.0, 1.0).toDouble();

      await docRef.set({
        'fruitState': fruitState,
        'damageProgress': clampedProgress,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('[FirebaseService] updateFruitState 오류: $e');
      return false;
    }
  }

  /// 6-1. 현재 과일 상태 및 손상 진행률만 조회
  Future getFruitState() async {
    try {
      final docRef = _currentFruitDoc();
      if (docRef == null) {
        return {'fruitState': 'healthy', 'damageProgress': 0.0};
      }

      final snapshot = await docRef.get();
      if (!snapshot.exists) {
        return {'fruitState': 'healthy', 'damageProgress': 0.0};
      }

      final data = snapshot.data() as Map?;
      return {
        'fruitState': data?['fruitState'] ?? 'healthy',
        'damageProgress': (data?['damageProgress'] ?? 0.0).toDouble(),
      };
    } catch (e) {
      debugPrint('[FirebaseService] getFruitState 오류: $e');
      return {'fruitState': 'healthy', 'damageProgress': 0.0};
    }
  }

  /// 6-2. 타이머 종료 상태 저장
  Future stopTimer() async {
    try {
      final docRef = _currentFruitDoc();
      if (docRef == null) return false;

      await docRef.set({
        'isTimerRunning': false,
        'pausedAt': null,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('[FirebaseService] stopTimer 오류: $e');
      return false;
    }
  }

  /// 7. 과일 및 타이머 데이터 초기화
  Future resetFruitData() async {
    try {
      final docRef = _currentFruitDoc();
      if (docRef == null) return false;

      await docRef.set({
        'startTime': null,
        'pausedAt': null,
        'totalPausedSeconds': 0,
        'isTimerRunning': false,
        'fruitState': 'healthy',
        'damageProgress': 0.0,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('[FirebaseService] resetFruitData 오류: $e');
      return false;
    }
  }

  /// 8. 실시간 과일 상태 스트림 구독
  Stream watchCurrentFruit() {
    final docRef = _currentFruitDoc();
    if (docRef == null) {
      return Stream.value(null);
    }
    return docRef.snapshots().map((snapshot) => snapshot.data());
  }

  /// 사용자별 미션 기록 컬렉션 참조 (users/{uid}/missions)
  CollectionReference? _missionsCollection() {
    final uid = getCurrentUserUid();
    if (uid == null) return null;
    return _firestore.collection('users').doc(uid).collection('missions');
  }

  /// 9. 완료/종료된 미션 기록 누적 저장
  Future saveMissionRecord({
    required String missionName,
    required String fruitId,
    required int limitMinutes,
    int? limitSeconds, // 테스트 모드 초 단위 지원용 추가
    required int actualSeconds,
    required bool isSuccess,
    required double damageProgress,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    try {
      final colRef = _missionsCollection();
      if (colRef == null) return false;

      await colRef.add({
        'missionName': missionName,
        'fruitId': fruitId,
        'limitMinutes': limitMinutes,
        'limitSeconds': limitSeconds ?? (limitMinutes * 60),
        'actualSeconds': actualSeconds,
        'isSuccess': isSuccess,
        'damageProgress': damageProgress.clamp(0.0, 1.0).toDouble(),
        'startTime': Timestamp.fromDate(startTime),
        'endTime': Timestamp.fromDate(endTime),
        'createdAt': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (e) {
      debugPrint('[FirebaseService] saveMissionRecord 오류: $e');
      return false;
    }
  }

  /// 10. 사용자별 이전 미션 기록 목록 조회 (종료 시간 기준 최신순 정렬)
  Future getMissionHistory() async {
    try {
      final colRef = _missionsCollection();
      if (colRef == null) return [];

      final querySnapshot = await colRef
          .orderBy('endTime', descending: true)
          .get();

      return querySnapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return {
          'missionId': doc.id,
          ...data,
        };
      }).toList();
    } catch (e) {
      debugPrint('[FirebaseService] getMissionHistory 오류: $e');
      return [];
    }
  }

  Map calculateFruitStatus({
    required int totalElapsedSeconds,
    required int limitSeconds,
  }) {
    if (limitSeconds <= 0) {
      return {
        'fruitState': 1,
        'stateName': 'healthy',
        'pollution': 0,
        'damageProgress': 0.0,
      };
    }

    final int overtimeSeconds =
    (totalElapsedSeconds - limitSeconds).clamp(0, 999999999);

    if (overtimeSeconds <= 0) {
      return {
        'fruitState': 1,
        'stateName': 'healthy',
        'pollution': 0,
        'damageProgress': 0.0,
      };
    }

    final double halfLimitSeconds = limitSeconds * 0.5;
    final int pollution = ((overtimeSeconds / halfLimitSeconds) * 100)
        .round()
        .clamp(0, 100);

    if (pollution >= 100) {
      return {
        'fruitState': 3,
        'stateName': 'damaged',
        'pollution': 100,
        'damageProgress': 1.0,
      };
    }

    return {
      'fruitState': 2,
      'stateName': 'eating',
      'pollution': pollution,
      'damageProgress': pollution / 100.0,
    };
  }
}