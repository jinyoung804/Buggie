import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class FirebaseService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // true: 테스트용, false: 실제 서비스용
  static const bool isTestMode = false;

  // 테스트 20초, 실제 서비스 5분
  static const int bugIntervalSeconds = isTestMode ? 20 : 300;

  // 2단계 진입 시간
  static const int eatingStartSeconds = bugIntervalSeconds * 2;

  // 3단계 진입 시간
  static const int damageLimitSeconds = bugIntervalSeconds * 6;

  String? getCurrentUserUid() => _auth.currentUser?.uid;

  DocumentReference<Map<String, dynamic>>? _currentFruitDoc() {
    final uid = getCurrentUserUid();
    if (uid == null) return null;

    return _firestore
        .collection('users')
        .doc(uid)
        .collection('fruitData')
        .doc('current');
  }

  // 1. 선택한 과일 저장
  Future<bool> saveSelectedFruit({
    required String fruitId,
    int limitMinutes = 60,
  }) async {
    try {
      final docRef = _currentFruitDoc();
      if (docRef == null) return false;

      await docRef.set({
        'fruitId': fruitId,
        'limitMinutes': limitMinutes,
        'limitSeconds': limitMinutes * 60,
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

  // 2. 현재 과일 및 타이머 상태 조회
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
      final data = await getCurrentFruit();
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

  // 3. 타이머 시작 시간 저장
  Future<bool> saveTimerStart({
    String? fruitId,
    int? limitMinutes,
    String? missionName,
    int? limitSeconds,
  }) async {
    try {
      final docRef = _currentFruitDoc();
      if (docRef == null) return false;

      final data = <String, dynamic>{
        'startTime': FieldValue.serverTimestamp(),
        'activeMissionId': FieldValue.delete(),
        'pausedAt': null,
        'totalPausedSeconds': 0,
        'isTimerRunning': true,
        'fruitState': 'healthy',
        'damageProgress': 0.0,
        'usedMilliseconds': FieldValue.delete(),
        'limitSeconds': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (fruitId != null) {
        data['fruitId'] = fruitId;
      }

      if (limitMinutes != null) {
        data['limitMinutes'] = limitMinutes;
        data['limitSeconds'] = limitSeconds ?? limitMinutes * 60;
      } else if (limitSeconds != null) {
        data['limitSeconds'] = limitSeconds;
      }

      if (missionName != null) {
        data['missionName'] = missionName.trim();
      }

      await docRef.set(data, SetOptions(merge: true));

      return true;
    } catch (e) {
      debugPrint('[FirebaseService] saveTimerStart 오류: $e');
      return false;
    }
  }

  // 4. 타이머 일시정지
  Future<bool> pauseTimer() async {
    try {
      final docRef = _currentFruitDoc();
      if (docRef == null) return false;

      final currentData = (await docRef.get()).data();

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

  // 5. 타이머 재개
  Future<bool> resumeTimer() async {
    try {
      final docRef = _currentFruitDoc();
      if (docRef == null) return false;

      final currentData = (await docRef.get()).data();
      if (currentData == null) return false;

      int additionalPausedSeconds = 0;

      final pausedAt = currentData['pausedAt'];

      if (pausedAt is Timestamp) {
        final diff = DateTime.now().difference(pausedAt.toDate()).inSeconds;

        additionalPausedSeconds = diff > 0 ? diff : 0;
      }

      final prevTotal =
          (currentData['totalPausedSeconds'] as num?)?.toInt() ?? 0;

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

  // 6. 과일 상태, 오염도, 사용 시간 저장
  Future<bool> updateFruitState({
    required String fruitState,
    required double damageProgress,
    int? usedMilliseconds,
    int? limitSeconds,
  }) async {
    try {
      final docRef = _currentFruitDoc();
      if (docRef == null) return false;

      final clampedProgress = damageProgress.clamp(0.0, 1.0).toDouble();

      // 오염도 100% 도달 시 기존 미션 실패 처리
      if (fruitState == 'damaged' && clampedProgress >= 1.0) {
        final missions = _missionsCollection();

        if (missions == null ||
            usedMilliseconds == null ||
            limitSeconds == null ||
            limitSeconds <= 0) {
          return false;
        }

        final actualSeconds = usedMilliseconds ~/ 1000;

        if (actualSeconds < limitSeconds + damageLimitSeconds) {
          return false;
        }

        return await _firestore.runTransaction<bool>((transaction) async {
          final snapshot = await transaction.get(docRef);
          final data = snapshot.data();

          if (data == null) return false;

          final missionId = data['activeMissionId'];

          if (missionId is! String || missionId.isEmpty) {
            debugPrint('미션 ID를 찾을 수 없습니다.');
            return false;
          }

          final missionRef = missions.doc(missionId);
          final missionSnapshot = await transaction.get(missionRef);
          final mission = missionSnapshot.data();

          if (mission == null ||
              mission['fruitId'] != data['fruitId'] ||
              mission['limitSeconds'] != limitSeconds ||
              data['isTimerRunning'] == true) {
            return false;
          }

          // 이미 실패 처리가 완료된 경우 중복 저장 방지
          if (mission['isSuccess'] == false &&
              mission['damageProgress'] == 1.0 &&
              data['fruitState'] == 'damaged') {
            return true;
          }

          // 기존 미션 기록 수정
          transaction.update(missionRef, {
            'isSuccess': false,
            'actualSeconds': actualSeconds,
            'damageProgress': 1.0,
            'pollution': 100,
            'fruitState': 'damaged',
            'endTime': FieldValue.serverTimestamp(),
          });

          // 현재 과일 상태 및 타이머 종료
          transaction.update(docRef, {
            'fruitState': 'damaged',
            'damageProgress': 1.0,
            'usedMilliseconds': usedMilliseconds,
            'limitSeconds': limitSeconds,
            'isTimerRunning': false,
            'pausedAt': null,
            'updatedAt': FieldValue.serverTimestamp(),
          });

          return true;
        });
      }

      await docRef.set({
        'fruitState': fruitState,
        'damageProgress': clampedProgress,

        if (usedMilliseconds != null) 'usedMilliseconds': usedMilliseconds,

        if (limitSeconds != null) 'limitSeconds': limitSeconds,

        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      return true;
    } catch (e) {
      debugPrint('[FirebaseService] updateFruitState 오류: $e');
      return false;
    }
  }

  // 6-1. 과일 상태 및 손상 진행률 조회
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

      final data = snapshot.data();

      return {
        'fruitState': data?['fruitState'] ?? 'healthy',
        'damageProgress': (data?['damageProgress'] ?? 0.0).toDouble(),
      };
    } catch (e) {
      debugPrint('[FirebaseService] getFruitState 오류: $e');

      return {'fruitState': 'healthy', 'damageProgress': 0.0};
    }
  }

  // 6-2. 타이머 종료
  Future<bool> stopTimer() async {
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

  // 7. 과일 및 타이머 데이터 초기화
  Future<bool> resetFruitData() async {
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
        'usedMilliseconds': FieldValue.delete(),
        'limitSeconds': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      return true;
    } catch (e) {
      debugPrint('[FirebaseService] resetFruitData 오류: $e');
      return false;
    }
  }

  // 8. 실시간 과일 상태 구독
  Stream watchCurrentFruit() {
    final docRef = _currentFruitDoc();

    if (docRef == null) {
      return Stream.value(null);
    }

    return docRef.snapshots().map((snapshot) => snapshot.data());
  }

  // 사용자별 미션 기록 컬렉션
  CollectionReference<Map<String, dynamic>>? _missionsCollection() {
    final uid = getCurrentUserUid();
    if (uid == null) return null;

    return _firestore.collection('users').doc(uid).collection('missions');
  }

  // 9. 미션 기록 저장
  Future<bool> saveMissionRecord({
    required String missionName,
    required String fruitId,
    required int limitMinutes,
    int? limitSeconds,
    required int actualSeconds,
    required bool isSuccess,
    required double damageProgress,
    required DateTime startTime,
    required DateTime endTime,
    bool finishTimer = false,
    int? usedMilliseconds,
  }) async {
    try {
      final colRef = _missionsCollection();

      if (colRef == null) return false;

      final seconds = limitSeconds ?? limitMinutes * 60;

      final progress = damageProgress.clamp(0.0, 1.0).toDouble();

      // 같은 미션의 저장 재시도 시 중복 방지
      final missionId = '${fruitId}_${startTime.microsecondsSinceEpoch}';

      final missionRef = colRef.doc(missionId);

      final batch = _firestore.batch();

      batch.set(missionRef, {
        'missionName': missionName,
        'fruitId': fruitId,
        'limitMinutes': limitMinutes,
        'limitSeconds': seconds,
        'actualSeconds': actualSeconds,
        'isSuccess': isSuccess,
        'damageProgress': progress,
        'startTime': Timestamp.fromDate(startTime),
        'endTime': Timestamp.fromDate(endTime),
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (finishTimer) {
        final currentRef = _currentFruitDoc();

        if (currentRef == null) return false;

        final status = calculateFruitStatus(
          totalElapsedSeconds: actualSeconds,
          limitSeconds: seconds,
        );

        batch.set(currentRef, {
          'activeMissionId': missionId,
          'isTimerRunning': false,
          'pausedAt': null,
          'missionName': missionName,
          'fruitId': fruitId,
          'limitSeconds': seconds,
          'usedMilliseconds': usedMilliseconds ?? actualSeconds * 1000,
          'fruitState': status['stateName'],
          'damageProgress': status['damageProgress'],
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      await batch.commit();

      return true;
    } catch (e) {
      debugPrint('[FirebaseService] saveMissionRecord 오류: $e');
      return false;
    }
  }

  Future getMissionHistory() async {
    try {
      final colRef = _missionsCollection();
      if (colRef == null) return [];

      final querySnapshot = await colRef
          .orderBy('endTime', descending: true)
          .get();

      return querySnapshot.docs.map((doc) {
        return <String, dynamic>{'missionId': doc.id, ...doc.data()};
      }).toList();
    } catch (e) {
      debugPrint('[FirebaseService] getMissionHistory 오류: $e');
      return [];
    }
  }

  // 11. 공통 오염도 및 애벌레 수 계산
  Map<String, dynamic> calculateFruitStatus({
    required int totalElapsedSeconds,
    required int limitSeconds,
  }) {
    // 아직 제한 시간에 도달하지 않은 경우
    if (limitSeconds <= 0 || totalElapsedSeconds < limitSeconds) {
      return {
        'fruitState': 1,
        'stateName': 'healthy',
        'pollution': 0,
        'damageProgress': 0.0,
        'bugCount': 0,
      };
    }

    final overtimeSeconds = totalElapsedSeconds - limitSeconds;

    // 3단계: 오염도 100%, 벌레 제거
    if (overtimeSeconds >= damageLimitSeconds) {
      return {
        'fruitState': 3,
        'stateName': 'damaged',
        'pollution': 100,
        'damageProgress': 1.0,
        'bugCount': 0,
      };
    }

    // 오염도 계산
    final int pollution = ((overtimeSeconds / damageLimitSeconds) * 100)
        .round()
        .clamp(0, 99)
        .toInt();

    // 제한 시간 도달 즉시 1마리
    // 이후 일정 시간마다 1마리씩 추가
    final int bugCount = (1 + overtimeSeconds ~/ bugIntervalSeconds)
        .clamp(1, 6)
        .toInt();

    // 2단계 진입 여부
    final bool isEating = overtimeSeconds >= eatingStartSeconds;

    return {
      'fruitState': isEating ? 2 : 1,
      'stateName': isEating ? 'eating' : 'healthy',
      'pollution': pollution,
      'damageProgress': pollution / 100.0,
      'bugCount': bugCount,
    };
  }
}
