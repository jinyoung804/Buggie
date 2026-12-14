import 'package:flutter/services.dart';

class UsageService {
  // Kotlin과 연결하는 MethodChannel
  static const MethodChannel _channel =
  MethodChannel('com.buggie/overlay');

  // 사용 정보 접근 권한 확인
  static Future<bool> checkUsagePermission() async {
    try {
      final bool result =
      await _channel.invokeMethod('checkUsagePermission');

      return result;
    } on PlatformException catch (e) {
      print('권한 확인 오류: ${e.message}');
      return false;
    }
  }

  // 사용 정보 접근 권한 설정 화면 열기
  static Future<void> requestUsagePermission() async {
    try {
      await _channel.invokeMethod('requestUsagePermission');
    } on PlatformException catch (e) {
      print('권한 설정 화면 이동 오류: ${e.message}');
    }
  }

  // 과일 선택 시점부터 스마트폰 사용 시간 가져오기
  static Future<int?> getUsageTimeSince(int startTime) async {
    try {
      final int? usageTime =
      await _channel.invokeMethod<int>(
        'getUsageTimeSince',
        {
          'startTime': startTime,
        },
      );

      return usageTime;
    } on PlatformException catch (e) {
      print('사용 시간 조회 오류: ${e.message}');
      return null;
    }
  }
}